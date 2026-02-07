import Foundation
import os

// This file requires MapLibre which is not available in unit tests.
// The entire implementation is conditionally compiled out for unit tests.
#if !UNIT_TESTS
    import MapLibre

    /// Blocks network tile requests to enforce offline-only map display.
    /// Downloaded tiles are served from MLNOfflineStorage cache, but new tile requests are blocked.
    final class OfflineNetworkBlocker: NSObject, MLNNetworkConfigurationDelegate, NetworkBlockingPolicy {
        /// Singleton instance.
        static let shared = OfflineNetworkBlocker()

        /// Logger for network blocking operations.
        private static let logger = Logger(
            subsystem: Bundle.main.bundleIdentifier ?? "MapOutClone",
            category: "NetworkBlocker"
        )

        /// Lock protecting isBlockingEnabled for thread-safe access.
        /// willSend() is called from MapLibre's networking thread.
        private let blockingLock = NSLock()

        /// Backing storage for isBlockingEnabled.
        private var _isBlockingEnabled: Bool = true

        /// Whether network blocking is enabled.
        /// When true, tile requests are blocked (offline-only mode).
        /// When false, all network requests are allowed (download mode).
        /// Thread-safe: uses lock since willSend() is called from background threads.
        var isBlockingEnabled: Bool {
            get {
                blockingLock.lock()
                defer { blockingLock.unlock() }
                return _isBlockingEnabled
            }
            set {
                blockingLock.lock()
                _isBlockingEnabled = newValue
                blockingLock.unlock()
                Self.logger.notice("⚙️ BLOCKING STATE CHANGED: \(newValue ? "ENABLED" : "DISABLED")")
            }
        }

        override private init() {
            super.init()
        }

        /// Centralized debug logger for verifying network blocking.
        private static let debugLogger = DebugFileLogger(
            fileURL: FileManager.default.temporaryDirectory
                .appendingPathComponent("network_blocker_debug.txt")
        )

        /// Configures the network blocker as the delegate for MLNNetworkConfiguration.
        /// Call this before creating any MLNMapView.
        static func configure() {
            MLNNetworkConfiguration.sharedManager.delegate = shared
            print("OfflineNetworkBlocker: Configured as network delegate")
            logDebug("Configured as network delegate")
        }

        /// Writes debug info to a file for verification.
        private static func logDebug(_ message: String) {
            debugLogger.log(message)
        }

        // MARK: - Active Download Tracking

        /// Active download regions with bounds and zoom information for per-region filtering.
        private var _activeDownloads: Set<ActiveDownloadRegion> = []

        /// Registers a region as actively downloading.
        /// Tile requests within this region's bounds and zoom range will be allowed.
        ///
        /// - Parameters:
        ///   - regionID: Unique identifier for the region
        ///   - bounds: Geographic bounds of the region
        ///   - minZoom: Minimum zoom level for the download
        ///   - maxZoom: Maximum zoom level for the download
        func addActiveDownload(regionID: UUID, bounds: CoordinateBounds, minZoom: Int, maxZoom: Int) {
            let region = ActiveDownloadRegion(
                regionID: regionID,
                bounds: bounds,
                minZoom: minZoom,
                maxZoom: maxZoom
            )
            blockingLock.lock()
            _activeDownloads.insert(region)
            let count = _activeDownloads.count
            blockingLock.unlock()
            Self.logger.notice("📥 Added active download: \(regionID), total: \(count)")
        }

        /// Removes a region from the active download set.
        /// Tile requests for this region will be blocked after removal.
        ///
        /// - Parameter regionID: Unique identifier for the region to remove
        func removeActiveDownload(regionID: UUID) {
            blockingLock.lock()
            _activeDownloads = _activeDownloads.filter { $0.regionID != regionID }
            let count = _activeDownloads.count
            blockingLock.unlock()
            Self.logger.notice("📤 Removed active download: \(regionID), remaining: \(count)")
        }

        /// Registers a completed region.
        ///
        /// Fail-closed policy: completed regions do not bypass network blocking.
        /// This hook is retained for compatibility with injected policies.
        func addCompletedDownload(regionID _: UUID, bounds _: CoordinateBounds, minZoom _: Int, maxZoom _: Int) {
            Self.logger.notice("ℹ️ Ignoring completed download registration (fail-closed policy)")
        }

        /// Removes completed-region bookkeeping.
        ///
        /// No-op under fail-closed policy.
        func removeCompletedDownload(regionID _: UUID) {}

        /// Whether any downloads are currently active.
        var hasActiveDownloads: Bool {
            blockingLock.lock()
            defer { blockingLock.unlock() }
            return !_activeDownloads.isEmpty
        }

        // MARK: - Per-Region Tile Filtering

        /// Checks if a tile URL should be allowed based on active download regions.
        ///
        /// - Parameter url: The tile URL to check
        /// - Returns: True if the tile is within any active download region's bounds and zoom range
        private func shouldAllowTile(_ url: URL) -> Bool {
            guard let coords = TileURLParser.parse(url) else { return false }

            blockingLock.lock()
            defer { blockingLock.unlock() }

            return _activeDownloads.contains { region in
                region.allowsTile(tileX: coords.tileX, tileY: coords.tileY, zoom: coords.zoom)
            }
        }

        // MARK: - MLNNetworkConfigurationDelegate

        /// Intercepts outgoing network requests.
        /// Uses per-region filtering: only tiles within active download regions are allowed.
        /// All other tile requests are blocked (served from MLNOfflineStorage cache if available).
        @objc func willSend(_ request: NSMutableURLRequest) -> NSMutableURLRequest {
            guard let url = request.url else { return request }

            // Global kill switch: when blocking is disabled, allow all requests through.
            // Used during testing and can serve as an emergency bypass.
            if !isBlockingEnabled {
                return request
            }

            let urlString = url.absoluteString
            let isContourRelated = urlString.contains("contours") || urlString.contains("contour")

            // Log contour-related requests prominently
            if isContourRelated {
                blockingLock.lock()
                let activeCount = _activeDownloads.count
                blockingLock.unlock()
                Self.logger.warning(
                    "🗻 CONTOUR: activeDownloads=\(activeCount), url=\(urlString.prefix(80))"
                )
            }

            // Allow style JSON and sprites to load from network
            // These are needed for initial style setup
            if urlString.contains("/styles/") ||
                urlString.contains("/sprites/")
            {
                Self.logDebug("ALLOW (resource): \(urlString.prefix(80))")
                return request
            }

            // TODO: Remove this temporary allowance once all font ranges are bundled and verified
            // Fonts SHOULD be bundled locally - network requests indicate missing ranges
            if urlString.contains("/fonts/") || urlString.contains("/glyphs/") {
                Self.logger.warning("⚠️ Font network request (should be bundled): \(urlString.prefix(100))")
                Self.logDebug("WARN (font - should be bundled): \(urlString.prefix(80))")
                return request
            }

            // Allow TileJSON metadata requests (e.g., tiles.json)
            // TileJSON is required for MapLibre to discover tile endpoints and layer schemas.
            // Both base tiles and contours need TileJSON to render correctly.
            if urlString.contains("tiles.json") {
                Self.logger.notice("✅ TILEJSON ALLOWED: \(urlString.prefix(100))")
                Self.logDebug("ALLOW (tilejson): \(urlString.prefix(80))")
                return request
            }

            // Check if this is a tile request
            // Covers vector tiles (.pbf), base map tiles (/planet/), and all raster PNG tiles
            // (elevation-tiles and map raster tiles like opentopomap)
            let isTileRequest = urlString.contains(".pbf") ||
                urlString.contains("/planet/") ||
                (urlString.hasSuffix(".png") && TileURLParser.parse(url) != nil)

            guard isTileRequest else {
                Self.logDebug("ALLOW (other): \(urlString.prefix(80))")
                return request
            }

            // Per-region filtering: allow tile if within any active download region
            if shouldAllowTile(url) {
                Self.logDebug("ALLOW (in active region): \(urlString.prefix(80))")
                if isContourRelated {
                    Self.logger.notice("✅ CONTOUR ALLOWED (in active region): \(urlString.prefix(100))")
                }
                return request
            }

            // Block tile - not in any active download region
            Self.logDebug("BLOCK (not in active region): \(urlString.prefix(80))")
            // Return request with invalid URL to block it
            // Using about:blank causes the request to fail immediately without network activity
            return NSMutableURLRequest(url: URL(string: "about:blank")!)
        }
    }
#else
    // Stub for unit tests that don't have MapLibre
    final class OfflineNetworkBlocker: NetworkBlockingPolicy {
        static let shared = OfflineNetworkBlocker()

        /// Lock protecting state for thread-safe access.
        private let blockingLock = NSLock()

        /// Backing storage for isBlockingEnabled.
        private var _isBlockingEnabled: Bool = true

        /// Whether network blocking is enabled.
        /// Thread-safe: mirrors production implementation.
        var isBlockingEnabled: Bool {
            get {
                blockingLock.lock()
                defer { blockingLock.unlock() }
                return _isBlockingEnabled
            }
            set {
                blockingLock.lock()
                _isBlockingEnabled = newValue
                blockingLock.unlock()
            }
        }

        /// Active download regions with bounds and zoom information.
        private var _activeDownloads: Set<ActiveDownloadRegion> = []

        private init() {}

        static func configure() {
            // No-op in unit tests
        }

        // MARK: - NetworkBlockingPolicy (stub implementations)

        /// Registers a region as actively downloading.
        ///
        /// - Parameters:
        ///   - regionID: Unique identifier for the region
        ///   - bounds: Geographic bounds of the region
        ///   - minZoom: Minimum zoom level for the download
        ///   - maxZoom: Maximum zoom level for the download
        func addActiveDownload(regionID: UUID, bounds: CoordinateBounds, minZoom: Int, maxZoom: Int) {
            let region = ActiveDownloadRegion(
                regionID: regionID,
                bounds: bounds,
                minZoom: minZoom,
                maxZoom: maxZoom
            )
            blockingLock.lock()
            _activeDownloads.insert(region)
            blockingLock.unlock()
        }

        /// Removes a region from the active download set.
        ///
        /// - Parameter regionID: Unique identifier for the region to remove
        func removeActiveDownload(regionID: UUID) {
            blockingLock.lock()
            _activeDownloads = _activeDownloads.filter { $0.regionID != regionID }
            blockingLock.unlock()
        }

        /// Registers a completed region.
        ///
        /// No-op under fail-closed policy.
        func addCompletedDownload(regionID _: UUID, bounds _: CoordinateBounds, minZoom _: Int, maxZoom _: Int) {}

        /// Removes completed-region bookkeeping.
        ///
        /// No-op under fail-closed policy.
        func removeCompletedDownload(regionID _: UUID) {}

        /// Whether any downloads are currently active.
        var hasActiveDownloads: Bool {
            blockingLock.lock()
            defer { blockingLock.unlock() }
            return !_activeDownloads.isEmpty
        }
    }
#endif
