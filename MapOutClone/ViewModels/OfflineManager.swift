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
    private var contourPacks: [UUID: MLNOfflinePack] = [:]
    private var packObservers: [UUID: NSObjectProtocol] = [:]
    private var contourObservers: [UUID: NSObjectProtocol] = [:]

    /// Repository for persisting region metadata.
    private let regionRepository: OfflineRegionRepository

    /// Policy for controlling network blocking during downloads.
    private var networkPolicy: NetworkBlockingPolicy

    /// Factory for resolving style URLs without exposing style internals.
    private let styleProviderFactory: (MapStyle) -> StyleProviding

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
    ///   - styleProviderFactory: Factory for building a style provider per map style.
    init(
        regionRepository: OfflineRegionRepository = FileOfflineRegionRepository(),
        networkPolicy: NetworkBlockingPolicy = OfflineNetworkBlocker.shared,
        styleProviderFactory: @escaping (MapStyle) -> StyleProviding = { style in
            MapStyleResolverStyleProvider(style: style, context: .display)
        }
    ) {
        self.regionRepository = regionRepository
        self.networkPolicy = networkPolicy
        self.styleProviderFactory = styleProviderFactory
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
    /// Downloads both the main map tiles and contour tiles for the region.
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

        // Create the offline region for main map tiles
        // IMPORTANT: Use the SAME style URL that the map uses for display.
        // MLNOfflineStorage caches tiles per style URL, so we must match exactly.
        let styleURL: URL
        do {
            styleURL = try styleProviderFactory(region.style).currentStyleURL()
        } catch {
            throw OfflineError.downloadFailed("Failed to get style URL for region \(region.id): \(error)")
        }
        let mainPackMessage = "📦 Main pack using style URL: \(styleURL.lastPathComponent) " +
            "(style: \(region.style.rawValue))"
        AppLogger.offline.info(mainPackMessage)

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

        // Start contour tiles download in parallel
        try await downloadContourPack(for: region, context: context)
    }

    /// Downloads contour tiles for a region.
    /// Uses the same style URL as the map display so tiles are cached correctly.
    private func downloadContourPack(for region: OfflineRegion, context: Data) async throws {
        let contourProvider = MapTilerContourProvider()
        let contourRange = "\(contourProvider.minZoom)-\(contourProvider.maxZoom)"
        let contourStartMessage = "Starting contour pack download for region \(region.id) " +
            "(minZoom-maxZoom=\(contourRange))"
        AppLogger.offline.info(contourStartMessage)

        // IMPORTANT: Use the SAME style URL that the map uses for display.
        // MLNOfflineStorage caches tiles per style URL, so we must match exactly.
        let styleURL: URL
        do {
            styleURL = try styleProviderFactory(region.style).currentStyleURL()
        } catch {
            AppLogger.offline.warning("Failed to get style URL for contour pack: \(error) - skipping")
            return
        }
        let contourPackMessage = "🗻 Contour pack using style URL: \(styleURL.lastPathComponent) " +
            "(style: \(region.style.rawValue))"
        AppLogger.offline.info(contourPackMessage)

        let contourRegion = MLNTilePyramidOfflineRegion(
            styleURL: styleURL,
            bounds: region.bounds.mlnCoordinateBounds,
            fromZoomLevel: Double(contourProvider.minZoom),
            toZoomLevel: Double(contourProvider.maxZoom)
        )

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            MLNOfflineStorage.shared.addPack(for: contourRegion, withContext: context) { [weak self] pack, error in
                if let error {
                    // Log but don't fail - contour download is supplementary
                    AppLogger.offline.warning("Failed to create contour pack: \(error.localizedDescription)")
                    continuation.resume()
                    return
                }

                guard let pack else {
                    AppLogger.offline.warning("Contour pack creation returned nil")
                    continuation.resume()
                    return
                }

                self?.contourPacks[region.id] = pack
                self?.observeContourPackProgress(pack, for: region.id)
                pack.resume()
                AppLogger.offline.info("Contour pack resumed for region \(region.id)")
                continuation.resume()
            }
        }
    }

    func deleteRegion(_ region: OfflineRegion) async throws {
        // Remove from our tracking
        regions.removeAll { $0.id == region.id }
        activePacks.removeValue(forKey: region.id)
        contourPacks.removeValue(forKey: region.id)

        if let observer = packObservers.removeValue(forKey: region.id) {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = contourObservers.removeValue(forKey: region.id) {
            NotificationCenter.default.removeObserver(observer)
        }

        saveRegionsToStorage()

        // Find and remove ALL matching packs from MLNOfflineStorage
        // (includes both main map pack and contour pack)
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

}
