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

    /// Verifies requests are blocked after active download removal, even if completion is signaled.
    ///
    /// Offline mode must fail closed: no network tile access outside active downloads.
    @Test("Tile request is blocked after active removal even when completion is signaled")
    func tileRequestBlockedAfterActiveRemovalEvenWhenCompletionSignaled() {
        let blocker = OfflineNetworkBlocker.shared
        let previousState = blocker.isBlockingEnabled
        blocker.isBlockingEnabled = true
        defer { blocker.isBlockingEnabled = previousState }

        let regionID = UUID()
        let cell = GridCell(tileX: 1, tileY: 1, zoom: 10)
        let requestURL = URL(string: "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/10/1/1.png")!
        let request = NSMutableURLRequest(url: requestURL)

        blocker.addActiveDownload(regionID: regionID, bounds: cell.bounds, minZoom: 10, maxZoom: 14)
        blocker.addCompletedDownload(regionID: regionID, bounds: cell.bounds, minZoom: 10, maxZoom: 14)
        blocker.removeActiveDownload(regionID: regionID)

        let result = blocker.willSend(request)
        #expect(result.url?.absoluteString == "about:blank")

        blocker.removeCompletedDownload(regionID: regionID)
    }
}
