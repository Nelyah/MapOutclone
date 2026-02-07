import Foundation
import Testing

/// Tests for MapStyleManager's isReady and prepareInitialStyle functionality.
@Suite("MapStyleManager Prepare Tests")
struct MapStyleManagerPrepareTests {
    // MARK: - isReady Tests

    @Test("isReady is initially false")
    func isReadyIsInitiallyFalse() {
        let manager = MapStyleManager()
        #expect(manager.isReady == false)
    }

    @Test("isReady becomes true after prepareInitialStyle for raster style")
    func isReadyBecomesTrueAfterPrepareForRasterStyle() async {
        let manager = MapStyleManager()
        manager.setStyle(.terrain) // Raster style

        await manager.prepareInitialStyle()

        #expect(manager.isReady == true)
    }

    @Test("isReady becomes true after prepareInitialStyle for vector style with mock fetcher")
    func isReadyBecomesTrueAfterPrepareForVectorStyle() async throws {
        let mockFetcher = MockStyleDataFetcher()

        // Set up mock response for the standard style URL
        let styleURL = MapStyle.standard.styleURL!
        let minimalStyleJSON: [String: Any] = [
            "version": 8,
            "name": "Test Style",
            "sources": [:],
            "layers": [],
        ]
        try mockFetcher.addMockStyleJSON(minimalStyleJSON, for: styleURL)

        let manager = MapStyleManager(
            styleFileManager: DefaultStyleFileManager(),
            contourProvider: makeTestContourProvider(),
            styleDataFetcher: mockFetcher
        )
        manager.setStyle(.standard) // Vector style

        await manager.prepareInitialStyle()

        #expect(manager.isReady == true)
    }

    // MARK: - prepareInitialStyle Behavior Tests

    @Test("currentRenderStyleURL returns valid URL for vector style after prepareInitialStyle")
    func currentRenderStyleURLValidAfterPrepareForVectorStyle() async throws {
        let mockFetcher = MockStyleDataFetcher()

        // Set up mock response for the standard style URL
        let styleURL = MapStyle.standard.styleURL!
        let minimalStyleJSON: [String: Any] = [
            "version": 8,
            "name": "Test Style",
            "sources": [:],
            "layers": [],
        ]
        try mockFetcher.addMockStyleJSON(minimalStyleJSON, for: styleURL)

        // Use a unique temp directory to ensure no cached files interfere
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        let styleFileManager = DefaultStyleFileManager(cacheDirectory: tempDir)

        let manager = MapStyleManager(
            styleFileManager: styleFileManager,
            contourProvider: makeTestContourProvider(),
            styleDataFetcher: mockFetcher
        )
        manager.setStyle(.standard) // Vector style

        // Before prepare, should be nil (no cached file, no vector cache populated)
        #expect(manager.currentRenderStyleURL == nil)

        await manager.prepareInitialStyle()

        // After prepare, should have a valid URL
        #expect(manager.currentRenderStyleURL != nil)
        #expect(manager.currentRenderStyleURL?.pathExtension == "json")

        // Cleanup
        try? FileManager.default.removeItem(at: tempDir)
    }

    @Test("prepareInitialStyle fetches vector style data via styleDataFetcher")
    func prepareInitialStyleFetchesVectorStyleData() async throws {
        let mockFetcher = MockStyleDataFetcher()

        // Set up mock response for the standard style URL
        let styleURL = MapStyle.standard.styleURL!
        let minimalStyleJSON: [String: Any] = [
            "version": 8,
            "name": "Test Style",
            "sources": [:],
            "layers": [],
        ]
        try mockFetcher.addMockStyleJSON(minimalStyleJSON, for: styleURL)

        let manager = MapStyleManager(
            styleFileManager: DefaultStyleFileManager(),
            contourProvider: makeTestContourProvider(),
            styleDataFetcher: mockFetcher
        )
        manager.setStyle(.standard) // Vector style

        // Verify no fetch yet
        #expect(mockFetcher.fetchedURLs.isEmpty)

        await manager.prepareInitialStyle()

        // Verify the style URL was fetched
        #expect(mockFetcher.fetchedURLs.contains(styleURL))
    }

    @Test("prepareInitialStyle does not fetch for raster style")
    func prepareInitialStyleDoesNotFetchForRasterStyle() async {
        let mockFetcher = MockStyleDataFetcher()

        let manager = MapStyleManager(
            styleFileManager: DefaultStyleFileManager(),
            contourProvider: makeTestContourProvider(),
            styleDataFetcher: mockFetcher
        )
        manager.setStyle(.terrain) // Raster style

        await manager.prepareInitialStyle()

        // Verify no fetch was made for raster style
        #expect(mockFetcher.fetchedURLs.isEmpty)
    }

    @Test("prepareInitialStyle sets isReady true even if fetch fails")
    func prepareInitialStyleSetsReadyEvenOnFetchFailure() async {
        let mockFetcher = MockStyleDataFetcher()
        mockFetcher.errorToThrow = StyleResolutionError.styleGenerationFailed(reason: "Network error")

        let manager = MapStyleManager(
            styleFileManager: DefaultStyleFileManager(),
            contourProvider: makeTestContourProvider(),
            styleDataFetcher: mockFetcher
        )
        manager.setStyle(.standard) // Vector style

        await manager.prepareInitialStyle()

        // isReady should still be true (we tried to prepare)
        // The style just won't render properly
        #expect(manager.isReady == true)
        #expect(manager.stylePreparationError != nil)
    }

    @Test("prepareInitialStyle clears previous stylePreparationError after success")
    func prepareInitialStyleClearsPreviousErrorAfterSuccess() async throws {
        let mockFetcher = MockStyleDataFetcher()
        mockFetcher.errorToThrow = StyleResolutionError.styleGenerationFailed(reason: "Network error")

        let manager = MapStyleManager(
            styleFileManager: DefaultStyleFileManager(),
            contourProvider: makeTestContourProvider(),
            styleDataFetcher: mockFetcher
        )
        manager.setStyle(.standard)

        await manager.prepareInitialStyle()
        #expect(manager.stylePreparationError != nil)

        mockFetcher.errorToThrow = nil
        let styleURL = MapStyle.standard.styleURL!
        let minimalStyleJSON: [String: Any] = [
            "version": 8,
            "name": "Recovery Style",
            "sources": [:],
            "layers": [],
        ]
        try mockFetcher.addMockStyleJSON(minimalStyleJSON, for: styleURL)

        await manager.prepareInitialStyle()

        #expect(manager.stylePreparationError == nil)
    }
}
