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

        /// Whether network blocking is enabled.
        /// When true, tile requests are blocked (offline-only mode).
        /// When false, all network requests are allowed (download mode).
        var isBlockingEnabled: Bool = true {
            didSet {
                Self.logger.notice("⚙️ BLOCKING STATE CHANGED: \(self.isBlockingEnabled ? "ENABLED" : "DISABLED")")
            }
        }

        override private init() {
            super.init()
        }

        /// Path to debug log file for verifying network blocking.
        private static let debugLogPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("network_blocker_debug.txt")

        /// Configures the network blocker as the delegate for MLNNetworkConfiguration.
        /// Call this before creating any MLNMapView.
        static func configure() {
            MLNNetworkConfiguration.sharedManager.delegate = shared
            print("OfflineNetworkBlocker: Configured as network delegate")
            logDebug("Configured as network delegate")
        }

        /// Writes debug info to a file for verification.
        private static func logDebug(_ message: String) {
            let timestamp = ISO8601DateFormatter().string(from: Date())
            let line = "[\(timestamp)] \(message)\n"
            if let data = line.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: debugLogPath.path) {
                    if let handle = try? FileHandle(forWritingTo: debugLogPath) {
                        handle.seekToEndOfFile()
                        handle.write(data)
                        handle.closeFile()
                    }
                } else {
                    try? data.write(to: debugLogPath)
                }
            }
        }

        // MARK: - MLNNetworkConfigurationDelegate

        /// Intercepts outgoing network requests.
        /// Blocks tile requests when offline-only mode is enabled by returning an invalid URL.
        @objc func willSend(_ request: NSMutableURLRequest) -> NSMutableURLRequest {
            let urlString = request.url?.absoluteString ?? ""
            let isContourRequest = urlString.contains("contours")

            // Log ALL contour requests prominently
            if isContourRequest {
                Self.logger.warning(
                    "🗻 CONTOUR REQUEST: blocking=\(self.isBlockingEnabled), url=\(urlString.prefix(120))"
                )
            }

            guard self.isBlockingEnabled else {
                // Download mode: allow all requests
                Self.logDebug("ALLOW (download mode): \(request.url?.absoluteString.prefix(80) ?? "nil")")
                if isContourRequest {
                    Self.logger.notice("✅ CONTOUR ALLOWED (download mode): \(urlString.prefix(100))")
                }
                return request
            }

            // Allow style JSON, sprites, and glyphs to load from network
            // These are needed for initial style setup
            if urlString.contains("/styles/") ||
                urlString.contains("/sprites/") ||
                urlString.contains("/fonts/") ||
                urlString.contains("/glyphs/")
            {
                print("OfflineNetworkBlocker: Allowing resource request: \(urlString.prefix(80))...")
                Self.logDebug("ALLOW (resource): \(urlString.prefix(80))")
                return request
            }

            // Block contour requests - they should be served from offline cache
            // If willSend is called, it means the tile is NOT in cache
            if isContourRequest {
                Self.logger.error(
                    "❌ CONTOUR NOT IN CACHE (blocking): \(urlString.prefix(100))"
                )
                Self.logDebug("BLOCK (contours - not in cache): \(urlString)")
                let blockedRequest = NSMutableURLRequest(url: URL(string: "about:blank")!)
                return blockedRequest
            }

            // Block tile requests (.pbf, .png tile URLs)
            // Downloaded tiles are served from MLNOfflineStorage cache automatically
            if urlString.contains(".pbf") ||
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
        var isBlockingEnabled: Bool = true

        private init() {}

        static func configure() {
            // No-op in unit tests
        }
    }
#endif
