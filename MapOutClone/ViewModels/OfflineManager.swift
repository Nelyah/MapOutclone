import CoreLocation
import Foundation
import MapLibre
import Observation
import os

/// Manages offline map regions including downloading, storage, and retrieval.
@Observable
@MainActor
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
    private let networkPolicy: NetworkBlockingPolicy

    /// Manager for map style resolution and download style URLs.
    private let styleManager: MapStyleManager

    /// Number of regions currently downloading.
    /// Uses region state (synchronous) rather than activePacks (async) to avoid race conditions
    /// where the view dismisses before all async pack registrations complete.
    var activeDownloadCount: Int {
        regions.filter { $0.state == .downloading }.count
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
    /// When enabled, resumes any interrupted downloads.
    var isDownloadModeEnabled: Bool = false {
        didSet {
            // NOTE: No longer syncs with network blocker.
            // Per-region filtering now handles network access via addActiveDownload/removeActiveDownload.
            Self.logDebug("isDownloadModeEnabled changed from \(oldValue) to \(isDownloadModeEnabled)")

            // When download mode is enabled, resume any interrupted downloads
            if isDownloadModeEnabled, !oldValue {
                #if !UNIT_TESTS
                    resumeIncompleteDownloads()
                #endif
            }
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
    ///   - regionRepository: Repository for storing region metadata. Uses file storage when nil.
    ///   - trailRepository: Repository for trail data persistence. Uses file storage when nil.
    ///   - networkPolicy: Policy for controlling network blocking during downloads. Uses `OfflineNetworkBlocker.shared` when nil.
    ///   - styleManager: Manager for resolving download style URLs.
    init(
        regionRepository: OfflineRegionRepository? = nil,
        trailRepository: TrailRepository? = nil,
        networkPolicy: NetworkBlockingPolicy? = nil,
        styleManager: MapStyleManager
    ) {
        self.regionRepository = regionRepository ?? FileOfflineRegionRepository()
        self.trailRepository = trailRepository ?? FileTrailRepository()
        self.networkPolicy = networkPolicy ?? OfflineNetworkBlocker.shared
        self.styleManager = styleManager
        Self.logDebug("OfflineManager init, instance=\(ObjectIdentifier(self))")
        loadRegionsFromStorage()
        syncWithOfflineStorage()
    }

    // MARK: - Region Persistence

    /// Upserts a region entry in memory.
    ///
    /// If a matching region exists, it is replaced. Otherwise a new
    /// region is appended. This behavior is required for launch-time
    /// recovery when packs exist but local metadata is missing.
    func updateRegion(_ region: OfflineRegion) {
        if let index = regions.firstIndex(where: { $0.id == region.id }) {
            regions[index] = region
        } else {
            regions.append(region)
        }
    }

    /// Atomically updates a region by ID and persists the change to storage.
    ///
    /// This eliminates the two-phase `updateRegion` + `saveRegionsToStorage` pattern,
    /// ensuring that a crash between the in-memory update and the disk write cannot
    /// cause state loss. Compliant with ADR-006 Rule 2.
    ///
    /// - Parameters:
    ///   - id: The unique identifier of the region to mutate.
    ///   - mutation: A closure that receives an `inout` reference to the region for modification.
    func mutateRegion(_ id: UUID, _ mutation: (inout OfflineRegion) -> Void) {
        guard let index = regions.firstIndex(where: { $0.id == id }) else { return }
        mutation(&regions[index])
        saveRegionsToStorage()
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

    /// Registers a region as actively downloading in the network policy.
    ///
    /// - Parameter region: The region whose tile requests should be allowed.
    func registerActiveDownload(for region: OfflineRegion) {
        networkPolicy.addActiveDownload(
            regionID: region.id,
            bounds: normalizedDownloadBounds(for: region),
            minZoom: region.minZoom,
            maxZoom: region.maxZoom
        )
    }

    /// Registers completion bookkeeping for a region.
    ///
    /// Fail-closed policy: completion does not grant network allowlisting.
    ///
    /// - Parameter region: The completed region to allowlist.
    func registerCompletedRegion(for _: OfflineRegion) {
        // No-op by design. Completed downloads must not bypass network blocking.
    }

    /// Returns normalized bounds used for both pack creation and network filtering.
    ///
    /// Using the same inset bounds for both systems keeps completion semantics
    /// consistent while preventing edge-touching neighbor tiles from being included.
    ///
    /// - Parameter region: Region whose bounds should be normalized.
    /// - Returns: Bounds inset by `MapConfig.offlineBoundsInsetEpsilon`.
    private func normalizedDownloadBounds(for region: OfflineRegion) -> CoordinateBounds {
        region.bounds.inset(by: MapConfig.offlineBoundsInsetEpsilon)
    }

    /// Unregisters a region from active download tracking.
    ///
    /// - Parameter regionID: The region identifier to unregister.
    func unregisterActiveDownload(regionID: UUID) {
        networkPolicy.removeActiveDownload(regionID: regionID)
    }

    /// Removes completion bookkeeping for a region.
    ///
    /// - Parameter regionID: The region identifier to unregister.
    func unregisterCompletedRegion(regionID _: UUID) {
        // No-op by design. Completion bookkeeping does not affect allowlisting.
    }

    /// Disables download mode when all active downloads have completed or failed.
    ///
    /// Called after any download state transition (completion, failure, deletion).
    /// Centralizes the "when to turn off download mode" decision so views
    /// don't need to manage this independently.
    func disableDownloadModeIfComplete() {
        guard isDownloadModeEnabled, activeDownloadCount == 0 else { return }
        Self.logDebug("All downloads complete/failed, disabling download mode")
        isDownloadModeEnabled = false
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

    /// Estimates the download size for a region based on Mercator tile counts.
    ///
    /// Uses the Web Mercator tile grid formula to accurately count tiles at each zoom level,
    /// then multiplies by an average tile size of ~25 KB.
    ///
    /// - Parameters:
    ///   - bounds: The geographic bounds of the region.
    ///   - style: The map style (unused in estimation, reserved for future per-style weighting).
    ///   - maxZoom: The maximum zoom level to download.
    /// - Returns: Estimated size in bytes.
    func estimateSize(bounds: CoordinateBounds, style _: MapStyle, maxZoom: Int) -> Int64 {
        let minZoom = Int(MapConfig.grayscaleThreshold)
        var totalTiles: Int64 = 0
        for zoom in minZoom ... maxZoom {
            totalTiles += Int64(mercatorTileCount(
                south: bounds.southwest.latitude,
                north: bounds.northeast.latitude,
                west: bounds.southwest.longitude,
                east: bounds.northeast.longitude,
                zoom: zoom
            ))
        }
        // ~25KB per tile average
        return totalTiles * 25000
    }

    /// Calculates the number of tiles at a given zoom level using Mercator projection.
    ///
    /// Converts geographic bounds to Slippy Map tile coordinates at the given zoom level,
    /// accounting for the non-linear Mercator latitude distortion. This produces accurate
    /// tile counts unlike a naive linear-latitude approach.
    ///
    /// - Parameters:
    ///   - south: Southern latitude of the bounding box.
    ///   - north: Northern latitude of the bounding box.
    ///   - west: Western longitude of the bounding box.
    ///   - east: Eastern longitude of the bounding box.
    ///   - zoom: The zoom level.
    /// - Returns: The number of tiles covering the bounding box at the given zoom level.
    private func mercatorTileCount(south: Double, north: Double, west: Double, east: Double, zoom: Int) -> Int {
        let tileCount = pow(2.0, Double(zoom))
        let xMin = Int(floor((west + 180.0) / 360.0 * tileCount))
        let xMax = Int(floor((east + 180.0) / 360.0 * tileCount))
        let yMin = Int(floor((1.0 - log(tan(north * .pi / 180.0) + 1.0 / cos(north * .pi / 180.0)) / .pi) / 2.0 * tileCount))
        let yMax = Int(floor((1.0 - log(tan(south * .pi / 180.0) + 1.0 / cos(south * .pi / 180.0)) / .pi) / 2.0 * tileCount))
        return max(1, (xMax - xMin + 1) * (yMax - yMin + 1))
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

        // Register with network blocker for per-region filtering
        registerActiveDownload(for: region)
        var shouldRollbackActiveDownload = true
        defer {
            if shouldRollbackActiveDownload {
                unregisterActiveDownload(regionID: region.id)

                mutateRegion(region.id) { $0.state = .failed }
                disableDownloadModeIfComplete()
            }
        }

        var mutableRegion = region
        mutableRegion.state = .downloading

        // Upsert in-memory region state before asynchronous operations.
        updateRegion(mutableRegion)
        saveRegionsToStorage()

        // Start trail fetch in parallel with tile download setup
        // Trail fetch runs concurrently and failures don't block tile download
        let trailBounds = mutableRegion.bounds
        async let trailResult = fetchTrailsGracefully(bounds: trailBounds)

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
            bounds: normalizedDownloadBounds(for: region).mlnCoordinateBounds,
            fromZoomLevel: Double(region.minZoom),
            toZoomLevel: Double(region.maxZoom)
        )

        // Encode region metadata as context
        let context = try JSONEncoder().encode(mutableRegion)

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

                Task { @MainActor [weak self] in
                    if let self {
                        self.activePacks[region.id] = pack
                        self.observePackProgress(pack, for: region.id)
                    }
                    pack.resume()
                    continuation.resume()
                }
            }
        }
        shouldRollbackActiveDownload = false

        // Await trail download result and save if successful
        // IMPORTANT: Re-read region from array to avoid overwriting state changes
        // made by pack progress observer while trails were downloading.
        if let trails = await trailResult {
            do {
                try trailRepository.saveTrails(trails, for: region.id)
                // Update only the hasTrailData flag, preserving current state
                mutateRegion(region.id) { $0.hasTrailData = true }
                AppLogger.offline.info(
                    "📦 Saved \(trails.count) trails for region \(region.name)"
                )
            } catch {
                AppLogger.offline.error("Failed to save trails: \(error.localizedDescription)")
            }
        }
    }

    func deleteRegion(_ region: OfflineRegion) async throws {
        // Ensure requests for this region are blocked immediately.
        unregisterActiveDownload(regionID: region.id)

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

        // Remove manager tracking after pack removals succeed.
        activePacks.removeValue(forKey: region.id)
        if let observer = packObservers.removeValue(forKey: region.id) {
            NotificationCenter.default.removeObserver(observer)
        }
        regions.removeAll { $0.id == region.id }

        // Delete cached trail data for this region
        try? trailRepository.deleteTrails(for: region.id)

        saveRegionsToStorage()
        disableDownloadModeIfComplete()
    }

    /// Pauses an active download and blocks further tile requests for that region.
    func pauseDownload(_ region: OfflineRegion) {
        activePacks[region.id]?.suspend()
        unregisterActiveDownload(regionID: region.id)
        mutateRegion(region.id) { $0.state = .pending }
        disableDownloadModeIfComplete()
    }

    /// Resumes a paused download. Does nothing if download mode is not enabled.
    func resumeDownload(_ region: OfflineRegion) {
        // ENFORCEMENT: No downloads allowed unless explicitly in download mode
        guard isDownloadModeEnabled else { return }

        if let pack = activePacks[region.id] {
            pack.resume()
            registerActiveDownload(for: region)
            mutateRegion(region.id) { $0.state = .downloading }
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

    // MARK: - Retry Mechanism

    /// Retries trail download for a region that is complete but missing trail data.
    ///
    /// This is useful when the initial trail download failed (e.g., HTTP 504)
    /// but the map tiles downloaded successfully.
    ///
    /// - Parameter region: The region to retry trail download for.
    /// - Returns: True if trails were successfully downloaded, false otherwise.
    @discardableResult
    func retryTrailDownload(for region: OfflineRegion) async -> Bool {
        guard region.state == .complete else {
            AppLogger.offline.warning("Cannot retry trail download - region not complete: \(region.name)")
            return false
        }

        guard !region.hasTrailData else {
            AppLogger.offline.info("Region already has trail data: \(region.name)")
            return true
        }

        AppLogger.offline.info("🔄 Retrying trail download for: \(region.name)")

        if let trails = await fetchTrailsGracefully(bounds: region.bounds) {
            do {
                try trailRepository.saveTrails(trails, for: region.id)
                mutateRegion(region.id) { $0.hasTrailData = true }
                AppLogger.offline.info("✅ Trail retry successful: \(trails.count) trails saved for \(region.name)")
                return true
            } catch {
                AppLogger.offline.error("Failed to save trails on retry: \(error.localizedDescription)")
                return false
            }
        }

        AppLogger.offline.warning("Trail retry failed for: \(region.name)")
        return false
    }

    /// Retries trail downloads for all complete regions that are missing trail data.
    ///
    /// - Returns: Number of regions that successfully got trail data.
    func retryAllMissingTrailDownloads() async -> Int {
        let regionsNeedingTrails = regions.filter { $0.state == .complete && !$0.hasTrailData }

        guard !regionsNeedingTrails.isEmpty else {
            AppLogger.offline.info("No regions need trail downloads")
            return 0
        }

        AppLogger.offline.info("🔄 Retrying trail downloads for \(regionsNeedingTrails.count) region(s)")

        var successCount = 0
        for region in regionsNeedingTrails {
            // Add a small delay between requests to avoid rate limiting
            if successCount > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
            }

            if await retryTrailDownload(for: region) {
                successCount += 1
            }
        }

        AppLogger.offline.info("✅ Trail retry complete: \(successCount)/\(regionsNeedingTrails.count) successful")
        return successCount
    }

    /// Retries a failed region download.
    ///
    /// This deletes the failed pack and starts a fresh download.
    ///
    /// - Parameter region: The failed region to retry.
    func retryFailedDownload(_ region: OfflineRegion) async throws {
        guard region.state == .failed else {
            AppLogger.offline.warning("Cannot retry - region not in failed state: \(region.name)")
            return
        }

        guard isDownloadModeEnabled else {
            throw OfflineError.downloadModeDisabled
        }

        AppLogger.offline.info("🔄 Retrying failed download: \(region.name)")

        // Create a fresh region with pending state
        var freshRegion = region
        freshRegion.state = .pending
        freshRegion.downloadProgress = 0

        // Remove any existing failed pack
        #if !UNIT_TESTS
            if let packs = MLNOfflineStorage.shared.packs {
                for pack in packs {
                    if let storedRegion = try? JSONDecoder().decode(OfflineRegion.self, from: pack.context),
                       storedRegion.id == region.id
                    {
                        try? await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                            MLNOfflineStorage.shared.removePack(pack) { error in
                                if let error {
                                    continuation.resume(throwing: error)
                                } else {
                                    continuation.resume()
                                }
                            }
                        }
                    }
                }
            }
        #endif

        // Start fresh download
        try await downloadRegion(freshRegion)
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
