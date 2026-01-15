import Foundation

// This file requires MapLibre which is not available in unit tests.
// The entire implementation is conditionally compiled out for unit tests.
#if !UNIT_TESTS
    import MapLibre

    /// Blocks network tile requests to enforce offline-only map display.
    /// Downloaded tiles are served from MLNOfflineStorage cache, but new tile requests are blocked.
    final class OfflineNetworkBlocker: NSObject, MLNNetworkConfigurationDelegate, NetworkBlockingPolicy {
        /// Singleton instance.
        static let shared = OfflineNetworkBlocker()

        /// Whether network blocking is enabled.
        /// When true, tile requests are blocked (offline-only mode).
        /// When false, all network requests are allowed (download mode).
        var isBlockingEnabled: Bool = true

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
            guard isBlockingEnabled else {
                // Download mode: allow all requests
                Self.logDebug("ALLOW (download mode): \(request.url?.absoluteString.prefix(80) ?? "nil")")
                return request
            }

            let urlString = request.url?.absoluteString ?? ""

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
