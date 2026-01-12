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

    var activeDownloadCount: Int {
        activePacks.count
    }

    // MARK: - Constants

    /// Average tile size in bytes for estimation (conservative estimate).
    private static let averageTileSizeBytes: Int64 = 25000 // ~25KB per tile

    /// Storage key for persisting regions metadata.
    private static let regionsStorageKey = "offline_regions"

    // MARK: - Initialization

    init() {
        loadRegionsFromStorage()
        syncWithOfflineStorage()
    }

    // MARK: - Size Estimation

    func estimateSize(bounds: CoordinateBounds, style _: MapStyle, maxZoom: Int) -> Int64 {
        let minZoom = Int(MapView.maxOnlineZoomLevel)
        var totalTiles: Int64 = 0

        for zoom in minZoom ... maxZoom {
            let tilesAtZoom = estimateTileCount(bounds: bounds, zoom: zoom)
            totalTiles += Int64(tilesAtZoom)
        }

        // Add hillshade tiles (DEM source) - roughly same coverage but lower max zoom
        let hillshadeMaxZoom = min(maxZoom, 14)
        for zoom in minZoom ... hillshadeMaxZoom {
            let tilesAtZoom = estimateTileCount(bounds: bounds, zoom: zoom)
            totalTiles += Int64(tilesAtZoom)
        }

        return totalTiles * Self.averageTileSizeBytes
    }

    private func estimateTileCount(bounds: CoordinateBounds, zoom: Int) -> Int {
        let tilesPerAxis = Double(1 << zoom) // 2^zoom

        // Convert lat/lon to tile coordinates
        let minTileX = Int(floor((bounds.southwest.longitude + 180) / 360 * tilesPerAxis))
        let maxTileX = Int(floor((bounds.northeast.longitude + 180) / 360 * tilesPerAxis))

        let minTileY = Int(floor(
            (1 - log(tan(bounds.northeast.latitude * .pi / 180) +
                    1 / cos(bounds.northeast.latitude * .pi / 180)) / .pi) / 2 * tilesPerAxis
        ))
        let maxTileY = Int(floor(
            (1 - log(tan(bounds.southwest.latitude * .pi / 180) +
                    1 / cos(bounds.southwest.latitude * .pi / 180)) / .pi) / 2 * tilesPerAxis
        ))

        let width = abs(maxTileX - minTileX) + 1
        let height = abs(maxTileY - minTileY) + 1

        return width * height
    }

    // MARK: - Download Management

    func downloadRegion(_ region: OfflineRegion) async throws {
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

    func resumeDownload(_ region: OfflineRegion) {
        if let pack = activePacks[region.id] {
            pack.resume()
            var mutableRegion = region
            mutableRegion.state = .downloading
            updateRegion(mutableRegion)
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
        if let url = style.styleURL {
            return url
        } else if let tileURL = style.tileURL {
            // For raster styles, we need to create and save a style JSON
            return try createRasterStyleURL(tileURLTemplate: tileURL)
        } else {
            throw OfflineError.invalidStyle
        }
    }

    private func createRasterStyleURL(tileURLTemplate: String) throws -> URL {
        let styleJSON = """
        {
            "version": 8,
            "name": "OfflineRaster",
            "sources": {
                "raster-tiles": {
                    "type": "raster",
                    "tiles": ["\(tileURLTemplate)"],
                    "tileSize": 256,
                    "minzoom": 0,
                    "maxzoom": 17
                }
            },
            "layers": [
                {
                    "id": "raster-layer",
                    "type": "raster",
                    "source": "raster-tiles",
                    "minzoom": 0,
                    "maxzoom": 22
                }
            ]
        }
        """

        let tempDir = FileManager.default.temporaryDirectory
        let styleURL = tempDir.appendingPathComponent("offline_raster_style.json")
        try styleJSON.write(to: styleURL, atomically: true, encoding: .utf8)
        return styleURL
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
        if pack.state == .complete {
            region.state = .complete
            region.downloadProgress = 1.0
            activePacks.removeValue(forKey: regionID)
            if let observer = packObservers.removeValue(forKey: regionID) {
                NotificationCenter.default.removeObserver(observer)
            }
        }

        updateRegion(region)
        saveRegionsToStorage()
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
        UserDefaults.standard.removeObject(forKey: Self.regionsStorageKey)
    }

    // MARK: - Persistence

    private func saveRegionsToStorage() {
        if let data = try? JSONEncoder().encode(regions) {
            UserDefaults.standard.set(data, forKey: Self.regionsStorageKey)
        }
    }

    private func loadRegionsFromStorage() {
        if let data = UserDefaults.standard.data(forKey: Self.regionsStorageKey),
           let storedRegions = try? JSONDecoder().decode([OfflineRegion].self, from: data)
        {
            regions = storedRegions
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

// MARK: - Errors

enum OfflineError: Error, LocalizedError {
    case packCreationFailed
    case invalidStyle
    case downloadFailed(String)

    var errorDescription: String? {
        switch self {
        case .packCreationFailed:
            "Failed to create offline pack"
        case .invalidStyle:
            "Invalid map style for offline download"
        case let .downloadFailed(message):
            "Download failed: \(message)"
        }
    }
}
