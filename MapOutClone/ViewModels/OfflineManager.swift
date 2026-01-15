import CoreLocation
import Foundation
import MapLibre
import Observation

/// Manages offline map regions including downloading, storage, and retrieval.
@Observable
final class OfflineManager: OfflineManaging {
    // MARK: - Properties

    private(set) var regions: [OfflineRegion] = []
    private var activePacks: [UUID: MLNOfflinePack] = [:]
    private var packObservers: [UUID: NSObjectProtocol] = [:]

    /// Repository for persisting region metadata.
    private let regionRepository: OfflineRegionRepository

    /// Policy for controlling network blocking during downloads.
    private var networkPolicy: NetworkBlockingPolicy

    var activeDownloadCount: Int {
        activePacks.count
    }

    /// Combined progress across all active downloads (0.0 to 1.0).
    var combinedProgress: Double {
        let downloadingRegions = regions.filter { $0.state == .downloading }
        guard !downloadingRegions.isEmpty else { return 0 }
        let total = downloadingRegions.reduce(0.0) { $0 + $1.downloadProgress }
        return total / Double(downloadingRegions.count)
    }

    /// Total bytes downloaded across all active downloads.
    var totalDownloadedBytes: Int64 {
        regions.filter { $0.state == .downloading }.reduce(0) { $0 + $1.sizeBytes }
    }

    /// Total size of all completed downloaded regions.
    var totalDownloadedSize: Int64 {
        regions.filter { $0.state == .complete }.reduce(0) { $0 + $1.sizeBytes }
    }

    /// Whether download mode is enabled. Downloads are only allowed when this is true.
    /// This prevents any tile downloads from occurring outside of the explicit download UI.
    /// When enabled, also unblocks network tile requests for downloading.
    var isDownloadModeEnabled: Bool = false {
        didSet {
            // Sync network blocker state: blocking should be DISABLED when downloads are ENABLED
            networkPolicy.isBlockingEnabled = !isDownloadModeEnabled
            Self.logDebug("isDownloadModeEnabled changed from \(oldValue) to \(isDownloadModeEnabled)")
        }
    }

    /// Debug log file for troubleshooting.
    private static let debugLogURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("offline_manager_debug.txt")

    /// Writes debug info to a file.
    private static func logDebug(_ message: String) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let line = "[\(timestamp)] \(message)\n"
        if let data = line.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: debugLogURL.path) {
                if let handle = try? FileHandle(forWritingTo: debugLogURL) {
                    handle.seekToEndOfFile()
                    handle.write(data)
                    handle.closeFile()
                }
            } else {
                try? data.write(to: debugLogURL)
            }
        }
    }

    // MARK: - Initialization

    /// Creates an OfflineManager with the given dependencies.
    ///
    /// - Parameters:
    ///   - regionRepository: Repository for storing region metadata.
    ///   - networkPolicy: Policy for controlling network blocking during downloads.
    init(
        regionRepository: OfflineRegionRepository = FileOfflineRegionRepository(),
        networkPolicy: NetworkBlockingPolicy = OfflineNetworkBlocker.shared
    ) {
        self.regionRepository = regionRepository
        self.networkPolicy = networkPolicy
        Self.logDebug("OfflineManager init, instance=\(ObjectIdentifier(self))")
        loadRegionsFromStorage()
        syncWithOfflineStorage()
    }

    // MARK: - Size Estimation

    func estimateSize(bounds: CoordinateBounds, style _: MapStyle, maxZoom: Int) -> Int64 {
        // Use grayscale threshold as min zoom - downloads start from where online tiles become grayscale
        let minZoom = Int(MapConfig.grayscaleThreshold)
        return TileSizeEstimator.estimateSize(bounds: bounds, minZoom: minZoom, maxZoom: maxZoom)
    }

    // MARK: - Download Management

    /// Starts downloading a region. Throws if download mode is not enabled.
    func downloadRegion(_ region: OfflineRegion) async throws {
        // ENFORCEMENT: No downloads allowed unless explicitly in download mode
        Self.logDebug("downloadRegion called, isDownloadModeEnabled=\(isDownloadModeEnabled)")
        guard isDownloadModeEnabled else {
            Self.logDebug("ERROR - download mode is disabled!")
            throw OfflineError.downloadModeDisabled
        }

        var mutableRegion = region
        mutableRegion.state = .downloading

        // Add to regions if not already present
        if !regions.contains(where: { $0.id == region.id }) {
            regions.append(mutableRegion)
        } else {
            updateRegion(mutableRegion)
        }

        saveRegionsToStorage()

        // Create the offline region
        let styleURL = try getStyleURL(for: region.style)

        let mlnRegion = MLNTilePyramidOfflineRegion(
            styleURL: styleURL,
            bounds: region.bounds.mlnCoordinateBounds,
            fromZoomLevel: Double(region.minZoom),
            toZoomLevel: Double(region.maxZoom)
        )

        // Encode region metadata as context
        let context = try JSONEncoder().encode(region)

        // Start the download
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            MLNOfflineStorage.shared.addPack(for: mlnRegion, withContext: context) { [weak self] pack, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                guard let pack else {
                    continuation.resume(throwing: OfflineError.packCreationFailed)
                    return
                }

                self?.activePacks[region.id] = pack
                self?.observePackProgress(pack, for: region.id)
                pack.resume()
                continuation.resume()
            }
        }
    }

    func deleteRegion(_ region: OfflineRegion) async throws {
        // Remove from our tracking
        regions.removeAll { $0.id == region.id }
        activePacks.removeValue(forKey: region.id)

        if let observer = packObservers.removeValue(forKey: region.id) {
            NotificationCenter.default.removeObserver(observer)
        }

        saveRegionsToStorage()

        // Find and remove from MLNOfflineStorage
        let packs = MLNOfflineStorage.shared.packs ?? []

        for pack in packs {
            let context = pack.context
            guard let storedRegion = try? JSONDecoder().decode(OfflineRegion.self, from: context),
                  storedRegion.id == region.id
            else { continue }

            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                MLNOfflineStorage.shared.removePack(pack) { error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume()
                    }
                }
            }
            break
        }
    }

    func pauseDownload(_ region: OfflineRegion) {
        activePacks[region.id]?.suspend()
        var mutableRegion = region
        mutableRegion.state = .pending
        updateRegion(mutableRegion)
    }

    /// Resumes a paused download. Does nothing if download mode is not enabled.
    func resumeDownload(_ region: OfflineRegion) {
        // ENFORCEMENT: No downloads allowed unless explicitly in download mode
        guard isDownloadModeEnabled else { return }

        if let pack = activePacks[region.id] {
            pack.resume()
            var mutableRegion = region
            mutableRegion.state = .downloading
            updateRegion(mutableRegion)
        }
    }

    /// Deletes all downloaded and pending regions.
    func deleteAllRegions() async throws {
        // Get all regions to delete
        let regionsToDelete = regions

        // Delete each region
        for region in regionsToDelete {
            try await deleteRegion(region)
        }
    }

    // MARK: - Region Queries

    func isRegionDownloaded(at coordinate: CLLocationCoordinate2D, zoom: Int, style: MapStyle) -> Bool {
        regions.contains { region in
            region.style == style &&
                region.state == .complete &&
                region.bounds.contains(coordinate) &&
                zoom >= region.minZoom &&
                zoom <= region.maxZoom
        }
    }

    func regionsContaining(coordinate: CLLocationCoordinate2D, style: MapStyle) -> [OfflineRegion] {
        regions.filter { region in
            region.style == style &&
                region.state == .complete &&
                region.bounds.contains(coordinate)
        }
    }

    // MARK: - Private Helpers

    private func getStyleURL(for style: MapStyle) throws -> URL {
        // Use MapStyleResolver for consistent style URL resolution.
        // Download context uses online URLs to fetch tiles from server.
        try MapStyleResolver.resolveStyleURL(for: style, context: .download)
    }

    private func observePackProgress(_ pack: MLNOfflinePack, for regionID: UUID) {
        let observer = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.MLNOfflinePackProgressChanged,
            object: pack,
            queue: .main
        ) { [weak self] notification in
            guard let pack = notification.object as? MLNOfflinePack else { return }
            self?.handlePackProgress(pack, for: regionID)
        }
        packObservers[regionID] = observer
    }

    private func handlePackProgress(_ pack: MLNOfflinePack, for regionID: UUID) {
        guard var region = regions.first(where: { $0.id == regionID }) else { return }

        let progress = pack.progress
        let completed = Double(progress.countOfResourcesCompleted)
        let expected = Double(progress.countOfResourcesExpected)

        // Calculate progress using expected count if available
        // Note: countOfResourcesExpected is a lower bound that may increase during download
        if expected > 0 {
            region.downloadProgress = min(completed / expected, 0.99) // Cap at 99% until truly complete
        }

        region.sizeBytes = Int64(progress.countOfBytesCompleted)

        // BUGFIX: Check pack.state for completion instead of comparing resource counts
        // pack.state == .complete (MLNOfflinePackStateComplete = 3) is the reliable indicator
        // because countOfResourcesExpected is only a lower bound and may increase during download
        let isComplete = pack.state == .complete
        if isComplete {
            region.state = .complete
            region.downloadProgress = 1.0
            activePacks.removeValue(forKey: regionID)
            if let observer = packObservers.removeValue(forKey: regionID) {
                NotificationCenter.default.removeObserver(observer)
            }
        }

        updateRegion(region)

        // Only persist to storage on completion - progress updates are transient UI state.
        // Saving on every progress notification causes severe CPU usage.
        if isComplete {
            saveRegionsToStorage()
            // Note: Download mode is disabled by GridDownloadView.onDisappear when user exits
            // and no downloads are active. We don't auto-disable here to avoid race conditions
            // where a quick-completing pack could disable download mode before all downloads start.
        }
    }

    private func updateRegion(_ region: OfflineRegion) {
        if let index = regions.firstIndex(where: { $0.id == region.id }) {
            regions[index] = region
        }
    }

    // MARK: - Testing Helpers

    /// Adds a region directly for testing purposes.
    /// This bypasses the actual download process.
    func addRegionForTesting(_ region: OfflineRegion) {
        if !regions.contains(where: { $0.id == region.id }) {
            regions.append(region)
        } else {
            updateRegion(region)
        }
    }

    /// Clears all regions for testing purposes.
    func clearRegionsForTesting() {
        regions.removeAll()
        try? regionRepository.clearAll()
    }

    // MARK: - Persistence

    private func saveRegionsToStorage() {
        do {
            try regionRepository.saveRegions(regions)
        } catch {
            Self.logDebug("Failed to save regions: \(error.localizedDescription)")
        }
    }

    private func loadRegionsFromStorage() {
        do {
            regions = try regionRepository.loadRegions()
        } catch {
            Self.logDebug("Failed to load regions: \(error.localizedDescription)")
            regions = []
        }
    }

    private func syncWithOfflineStorage() {
        // Sync our metadata with actual MLNOfflineStorage state on launch
        guard let packs = MLNOfflineStorage.shared.packs else { return }

        for pack in packs {
            let context = pack.context
            guard var storedRegion = try? JSONDecoder().decode(OfflineRegion.self, from: context) else {
                continue
            }

            // Update our tracking with the actual pack
            activePacks[storedRegion.id] = pack

            // BUGFIX: Sync our stored state with the actual pack state
            // This handles cases where download completed while app was closed/backgrounded
            if pack.state == .complete && storedRegion.state != .complete {
                storedRegion.state = .complete
                storedRegion.downloadProgress = 1.0
                storedRegion.sizeBytes = Int64(pack.progress.countOfBytesCompleted)
                updateRegion(storedRegion)
                activePacks.removeValue(forKey: storedRegion.id)
            } else if pack.state == .active || storedRegion.state == .downloading {
                // Pack is actively downloading or was downloading - resume observation
                observePackProgress(pack, for: storedRegion.id)
            }
        }

        // Save any state changes we made during sync
        saveRegionsToStorage()
    }
}
