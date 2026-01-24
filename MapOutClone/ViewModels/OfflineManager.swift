import CoreLocation
import Foundation
import MapLibre
import Observation
import os

/// Manages offline map regions including downloading, storage, and retrieval.
@Observable
final class OfflineManager: OfflineManaging {
    // MARK: - Properties

    private(set) var regions: [OfflineRegion] = []
    private var activePacks: [UUID: MLNOfflinePack] = [:]
    private var packObservers: [UUID: NSObjectProtocol] = [:]

    /// Repository for persisting region metadata.
    private let regionRepository: OfflineRegionRepository

    /// Repository for trail data persistence.
    private let trailRepository: TrailRepository

    /// Policy for controlling network blocking during downloads.
    private var networkPolicy: NetworkBlockingPolicy

    /// Manager for map style resolution and download style URLs.
    private let styleManager: MapStyleManager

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

    /// Centralized debug logger for troubleshooting.
    private static let debugLogger = DebugFileLogger(
        fileURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("offline_manager_debug.txt")
    )

    /// Writes debug info to a file.
    private static func logDebug(_ message: String) {
        debugLogger.log(message)
    }

    // MARK: - Initialization

    /// Creates an OfflineManager with the given dependencies.
    ///
    /// - Parameters:
    ///   - regionRepository: Repository for storing region metadata.
    ///   - trailRepository: Repository for trail data persistence.
    ///   - networkPolicy: Policy for controlling network blocking during downloads.
    ///   - styleManager: Manager for resolving download style URLs.
    init(
        regionRepository: OfflineRegionRepository = FileOfflineRegionRepository(),
        trailRepository: TrailRepository = FileTrailRepository(),
        networkPolicy: NetworkBlockingPolicy = OfflineNetworkBlocker.shared,
        styleManager: MapStyleManager
    ) {
        self.regionRepository = regionRepository
        self.trailRepository = trailRepository
        self.networkPolicy = networkPolicy
        self.styleManager = styleManager
        Self.logDebug("OfflineManager init, instance=\(ObjectIdentifier(self))")
        loadRegionsFromStorage()
        syncWithOfflineStorage()
    }

    // MARK: - Region Persistence

    /// Updates a region entry in memory if it already exists.
    func updateRegion(_ region: OfflineRegion) {
        if let index = regions.firstIndex(where: { $0.id == region.id }) {
            regions[index] = region
        }
    }

    /// Persists regions using the configured repository.
    func saveRegionsToStorage() {
        do {
            try regionRepository.saveRegions(regions)
        } catch {
            Self.logDebug("Failed to save regions: \(error.localizedDescription)")
        }
    }

    /// Loads regions from the configured repository.
    func loadRegionsFromStorage() {
        do {
            regions = try regionRepository.loadRegions()
        } catch {
            Self.logDebug("Failed to load regions: \(error.localizedDescription)")
            regions = []
        }
    }

    // MARK: - Pack Tracking

    /// Tracks an active offline pack for the given region.
    func trackActivePack(_ pack: MLNOfflinePack, for regionID: UUID) {
        activePacks[regionID] = pack
    }

    /// Removes the active offline pack for the given region.
    func clearActivePack(for regionID: UUID) {
        activePacks.removeValue(forKey: regionID)
    }

    /// Stores the observer token for pack progress updates.
    func storePackObserver(_ observer: NSObjectProtocol, for regionID: UUID) {
        packObservers[regionID] = observer
    }

    /// Removes and returns the observer token for pack progress updates.
    func removePackObserver(for regionID: UUID) -> NSObjectProtocol? {
        packObservers.removeValue(forKey: regionID)
    }

    /// Updates a region entry for tests without touching persistence.
    /// Internal method accessible via @testable import.
    func applyRegionForTesting(_ region: OfflineRegion) {
        if let index = regions.firstIndex(where: { $0.id == region.id }) {
            regions[index] = region
        } else {
            regions.append(region)
        }
    }

    /// Clears all regions for tests without touching persistence.
    /// Internal method accessible via @testable import.
    func applyClearRegionsForTesting() {
        regions.removeAll()
    }

    // MARK: - Size Estimation

    func estimateSize(bounds: CoordinateBounds, style _: MapStyle, maxZoom: Int) -> Int64 {
        // Use grayscale threshold as min zoom - downloads start from where online tiles become grayscale
        let minZoom = Int(MapConfig.grayscaleThreshold)
        return TileSizeEstimator.estimateSize(bounds: bounds, minZoom: minZoom, maxZoom: maxZoom)
    }

    // MARK: - Download Management

    /// Fetches trails from Overpass API, gracefully handling errors.
    ///
    /// Trail download failures should not block the main region download,
    /// so this method returns nil on any error rather than throwing.
    ///
    /// - Parameter bounds: The geographic bounds to fetch trails for.
    /// - Returns: Array of cached trails, or nil if the fetch failed.
    private func fetchTrailsGracefully(bounds: CoordinateBounds) async -> [CachedTrail]? {
        do {
            return try await OverpassQueryService.fetchTrails(bounds: bounds)
        } catch {
            AppLogger.offline.warning("Trail download failed: \(error.localizedDescription)")
            return nil
        }
    }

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

        // Start trail fetch in parallel with tile download setup
        // Trail fetch runs concurrently and failures don't block tile download
        async let trailResult = fetchTrailsGracefully(bounds: mutableRegion.bounds)

        // Create the offline region for main map tiles
        // IMPORTANT: Use the download style URL which includes ALL sources for caching.
        // MLNOfflineStorage caches tiles per style URL, so consistency matters.
        let styleURL: URL
        do {
            styleURL = try await styleManager.downloadStyleURLAsync(for: region.style)
        } catch {
            throw OfflineError.downloadFailed("Failed to get style URL for region \(region.id): \(error)")
        }
        AppLogger.offline.info(
            "📦 Main pack using style URL: \(styleURL.lastPathComponent, privacy: .public)"
        )
        AppLogger.offline.info(
            "📦 Main pack style: \(region.style.rawValue, privacy: .public)"
        )

        let mlnRegion = MLNTilePyramidOfflineRegion(
            styleURL: styleURL,
            bounds: region.bounds.mlnCoordinateBounds,
            fromZoomLevel: Double(region.minZoom),
            toZoomLevel: Double(region.maxZoom)
        )

        // Encode region metadata as context
        let context = try JSONEncoder().encode(region)

        // Start the main map download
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

        // Await trail download result and save if successful
        if let trails = await trailResult {
            do {
                try trailRepository.saveTrails(trails, for: mutableRegion.id)
                mutableRegion.hasTrailData = true
                updateRegion(mutableRegion)
                saveRegionsToStorage()
                AppLogger.offline.info(
                    "📦 Saved \(trails.count) trails for region \(mutableRegion.name)"
                )
            } catch {
                AppLogger.offline.error("Failed to save trails: \(error.localizedDescription)")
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

        // Delete cached trail data for this region
        try? trailRepository.deleteTrails(for: region.id)

        saveRegionsToStorage()

        // Find and remove ALL matching packs from MLNOfflineStorage
        // (includes all packs associated with the region context)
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
            // Don't break - continue to remove all packs matching this region
        }
    }

    func pauseDownload(_ region: OfflineRegion) {
        activePacks[region.id]?.suspend()
        var mutableRegion = region
        mutableRegion.state = .pending
        updateRegion(mutableRegion)
        saveRegionsToStorage()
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
            saveRegionsToStorage()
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
}
