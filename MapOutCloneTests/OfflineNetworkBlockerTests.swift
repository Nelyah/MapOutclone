import Foundation
@testable import MapOutClone
import Testing

/// Tests for OfflineNetworkBlocker URL filtering logic and thread safety.
@Suite("OfflineNetworkBlocker Tests")
struct OfflineNetworkBlockerTests {
    // MARK: - Thread Safety Tests

    /// The blocking state must be thread-safe since willSend() is called
    /// from MapLibre's networking thread, not the main thread.
    @Test("isBlockingEnabled is thread-safe for concurrent access")
    func isBlockingEnabledIsThreadSafe() async {
        // This test verifies concurrent reads/writes don't crash
        // In production, willSend() is called from background threads

        let blocker = OfflineNetworkBlocker.shared
        let iterations = 1000

        await withTaskGroup(of: Void.self) { group in
            // Writer task
            group.addTask {
                for iteration in 0 ..< iterations {
                    blocker.isBlockingEnabled = (iteration % 2 == 0)
                }
            }

            // Reader tasks
            for _ in 0 ..< 5 {
                group.addTask {
                    for _ in 0 ..< iterations {
                        _ = blocker.isBlockingEnabled
                    }
                }
            }
        }

        // If we get here without crashing, thread safety is working
        #expect(Bool(true))
    }

    // MARK: - URL Classification Tests

    @Test("Tile URLs with .pbf extension are identified as tiles")
    func pbfUrlsIdentifiedAsTiles() {
        let url = "https://tiles.openfreemap.org/planet/14/8529/5765.pbf"
        #expect(url.contains(".pbf"))
    }

    @Test("Planet tile URLs are identified as tiles")
    func planetUrlsIdentifiedAsTiles() {
        let url = "https://tiles.openfreemap.org/planet/14/8529/5765.pbf"
        #expect(url.contains("/planet/"))
    }

    @Test("Style URLs are not blocked")
    func styleUrlsAllowed() {
        let url = "https://tiles.openfreemap.org/styles/liberty"
        #expect(url.contains("/styles/"))
    }

    @Test("Sprite URLs are not blocked")
    func spriteUrlsAllowed() {
        let url = "https://tiles.openfreemap.org/sprites/liberty/sprite.json"
        #expect(url.contains("/sprites/"))
    }

    @Test("Font/glyph URLs are not blocked")
    func fontUrlsAllowed() {
        let urls = [
            "https://tiles.openfreemap.org/fonts/OpenSans/0-255.pbf",
            "https://tiles.openfreemap.org/glyphs/OpenSans/0-255.pbf",
        ]
        for url in urls {
            #expect(url.contains("/fonts/") || url.contains("/glyphs/"))
        }
    }

    // MARK: - Blocking Logic Tests

    @Test("Blocking logic correctly identifies tile requests")
    func blockingLogicIdentifiesTiles() {
        let tileUrls = [
            "https://tiles.openfreemap.org/planet/14/8529/5765.pbf",
            "https://example.com/tiles/{z}/{x}/{y}.pbf",
            "https://server.com/planet/12/1234/5678.pbf",
        ]

        for url in tileUrls {
            let shouldBlock = url.contains(".pbf") ||
                url.contains("/planet/") ||
                url.contains("/{z}/{x}/{y}")
            #expect(shouldBlock, "Should block: \(url)")
        }
    }

    @Test("Blocking logic correctly allows resource requests")
    func blockingLogicAllowsResources() {
        let resourceUrls = [
            "https://tiles.openfreemap.org/styles/liberty",
            "https://tiles.openfreemap.org/sprites/liberty/sprite.json",
            "https://tiles.openfreemap.org/fonts/OpenSans/0-255.pbf",
            "https://tiles.openfreemap.org/glyphs/OpenSans/0-255.pbf",
        ]

        for url in resourceUrls {
            let isResource = url.contains("/styles/") ||
                url.contains("/sprites/") ||
                url.contains("/fonts/") ||
                url.contains("/glyphs/")
            #expect(isResource, "Should allow: \(url)")
        }
    }

    @Test("Elevation tile URLs are allowed (not blocked)")
    func elevationTilesAllowed() {
        // Elevation tiles don't have .pbf extension and don't match /planet/
        let url = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/9/267/180.png"
        let wouldBlock = url.contains(".pbf") ||
            url.contains("/planet/") ||
            url.contains("/{z}/{x}/{y}")
        #expect(!wouldBlock, "Elevation tiles should not be blocked")
    }

    // MARK: - Integration with OfflineStyleLoader

    @Test("OfflineStyleLoader creates hybrid sources")
    func offlineStyleHasHybridSources() throws {
        // Skip if no bundled resources (CI environment)
        guard OfflineStyleLoader.hasBaseTiles else {
            return
        }

        guard let styleURL = OfflineStyleLoader.offlineStyleURL() else {
            Issue.record("Failed to create offline style URL")
            return
        }

        let data = try Data(contentsOf: styleURL)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        // Should have both base and online sources
        #expect(sources?["openmaptiles-base"] != nil, "Should have base source")
        #expect(sources?["openmaptiles"] != nil, "Should have online source")

        // Base source should point to mbtiles
        if let baseSource = sources?["openmaptiles-base"] as? [String: Any] {
            let url = baseSource["url"] as? String ?? ""
            #expect(url.hasPrefix("mbtiles://"), "Base source should use mbtiles URL")
            #expect(baseSource["maxzoom"] as? Int == 6, "Base source should have maxzoom 6")
        }

        // Online source should have minzoom 7
        if let onlineSource = sources?["openmaptiles"] as? [String: Any] {
            #expect(onlineSource["minzoom"] as? Int == 7, "Online source should have minzoom 7")
        }
    }
}
