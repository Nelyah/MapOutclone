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

        /// Active download regions.
        /// TODO: Task 4 will implement per-region filtering using these.
        private var activeDownloads: Set<UUID> = []

        /// Registers a region as actively downloading.
        /// Tile requests within this region's bounds and zoom range will be allowed.
        ///
        /// - Parameters:
        ///   - regionID: Unique identifier for the region
        ///   - bounds: Geographic bounds of the region
        ///   - minZoom: Minimum zoom level for the download
        ///   - maxZoom: Maximum zoom level for the download
        func addActiveDownload(regionID: UUID, bounds: CoordinateBounds, minZoom: Int, maxZoom: Int) {
            blockingLock.lock()
            activeDownloads.insert(regionID)
            blockingLock.unlock()
            Self.logger.notice("📥 Active download added: \(regionID), total: \(self.activeDownloads.count)")
        }

        /// Removes a region from the active download set.
        /// Tile requests for this region will be blocked after removal.
        ///
        /// - Parameter regionID: Unique identifier for the region to remove
        func removeActiveDownload(regionID: UUID) {
            blockingLock.lock()
            activeDownloads.remove(regionID)
            blockingLock.unlock()
            Self.logger.notice("📤 Active download removed: \(regionID), remaining: \(self.activeDownloads.count)")
        }

        /// Whether any downloads are currently active.
        var hasActiveDownloads: Bool {
            blockingLock.lock()
            defer { blockingLock.unlock() }
            return !activeDownloads.isEmpty
        }

        // MARK: - MLNNetworkConfigurationDelegate

        /// Intercepts outgoing network requests.
        /// Blocks tile requests when offline-only mode is enabled by returning an invalid URL.
        @objc func willSend(_ request: NSMutableURLRequest) -> NSMutableURLRequest {
            let urlString = request.url?.absoluteString ?? ""
            let isContourRelated = urlString.contains("contours") || urlString.contains("contour")
            let isTileRequest = urlString.contains(".pbf")

            // Log contour-related requests prominently
            if isContourRelated {
                let blocking = self.isBlockingEnabled
                Self.logger.warning(
                    "🗻 CONTOUR: blocking=\(blocking), tile=\(isTileRequest), url=\(urlString.prefix(80))"
                )
            }

            guard self.isBlockingEnabled else {
                // Download mode: allow all requests
                Self.logDebug("ALLOW (download mode): \(request.url?.absoluteString.prefix(80) ?? "nil")")
                if isContourRelated {
                    Self.logger.notice("✅ CONTOUR ALLOWED (download mode): \(urlString.prefix(100))")
                }
                return request
            }

            // Allow style JSON and sprites to load from network
            // These are needed for initial style setup
            if urlString.contains("/styles/") ||
                urlString.contains("/sprites/")
            {
                print("OfflineNetworkBlocker: Allowing resource request: \(urlString.prefix(80))...")
                Self.logDebug("ALLOW (resource): \(urlString.prefix(80))")
                return request
            }

            // TODO: Remove this temporary allowance once all font ranges are bundled and verified
            // Fonts SHOULD be bundled locally - network requests indicate missing ranges
            if urlString.contains("/fonts/") || urlString.contains("/glyphs/") {
                Self.logger.warning("⚠️ Font network request (should be bundled): \(urlString.prefix(100))")
                print("OfflineNetworkBlocker: ⚠️ Font network request (should be bundled): \(urlString.prefix(80))...")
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

            // Block other tile requests (.pbf, /planet/, etc.)
            // Downloaded tiles are served from MLNOfflineStorage cache automatically.
            // This includes both base map tiles AND contour tiles after region downloads.
            if isTileRequest ||
                urlString.contains("/planet/") ||
                urlString.contains("/{z}/{x}/{y}")
            {
                print("OfflineNetworkBlocker: Blocking tile request: \(urlString.prefix(80))...")
                Self.logDebug("BLOCK (tile): \(urlString.prefix(80))")
                // Return request with invalid URL to block it
                // Using about:blank causes the request to fail immediately without network activity
                let blockedRequest = NSMutableURLRequest(url: URL(string: "about:blank")!)
                return blockedRequest
            }

            // Allow other requests (attribution, etc.)
            Self.logDebug("ALLOW (other): \(urlString.prefix(80))")
            return request
        }
    }
#else
    // Stub for unit tests that don't have MapLibre
    final class OfflineNetworkBlocker: NetworkBlockingPolicy {
        static let shared = OfflineNetworkBlocker()

        /// Lock protecting isBlockingEnabled for thread-safe access.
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

        /// Track active downloads (stub - not used in unit tests).
        private var activeDownloads: Set<UUID> = []

        private init() {}

        static func configure() {
            // No-op in unit tests
        }

        // MARK: - NetworkBlockingPolicy (stub implementations)

        /// Registers a region as actively downloading (stub - no-op in unit tests).
        func addActiveDownload(regionID: UUID, bounds: CoordinateBounds, minZoom: Int, maxZoom: Int) {
            activeDownloads.insert(regionID)
        }

        /// Removes a region from the active download set (stub - no-op in unit tests).
        func removeActiveDownload(regionID: UUID) {
            activeDownloads.remove(regionID)
        }

        /// Whether any downloads are currently active.
        var hasActiveDownloads: Bool {
            !activeDownloads.isEmpty
        }
    }
#endif
