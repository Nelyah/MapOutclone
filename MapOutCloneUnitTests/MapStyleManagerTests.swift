import Foundation
import Testing

@Suite("MapStyleManager Tests")
struct MapStyleManagerTests {
    // MARK: - Initialization Tests

    @Test("Default style is standard")
    func defaultStyleIsStandard() {
        let manager = MapStyleManager()
        #expect(manager.currentStyle == .standard)
    }

    @Test("Manager initializes with non-empty available styles")
    func managerInitializesWithNonEmptyAvailableStyles() {
        let manager = MapStyleManager()
        #expect(!manager.availableStyles.isEmpty)
    }

    // MARK: - Style Switching Tests

    @Test("Can switch to standard style")
    func canSwitchToStandardStyle() {
        let manager = MapStyleManager()
        manager.setStyle(.standard)
        #expect(manager.currentStyle == .standard)
    }

    @Test("Can switch back to terrain style")
    func canSwitchBackToTerrainStyle() {
        let manager = MapStyleManager()
        manager.setStyle(.standard)
        manager.setStyle(.terrain)
        #expect(manager.currentStyle == .terrain)
    }

    @Test("Setting same style is idempotent")
    func settingSameStyleIsIdempotent() {
        let manager = MapStyleManager()
        let initialStyle = manager.currentStyle
        manager.setStyle(initialStyle)
        #expect(manager.currentStyle == initialStyle)
    }

    @Test("Can cycle through all styles")
    func canCycleThroughAllStyles() {
        let manager = MapStyleManager()
        for style in MapStyle.allCases {
            manager.setStyle(style)
            #expect(manager.currentStyle == style)
        }
    }

    // MARK: - Available Styles Tests

    @Test("Available styles includes all cases")
    func availableStylesIncludesAllCases() {
        let manager = MapStyleManager()
        #expect(manager.availableStyles == MapStyle.allCases)
    }

    @Test("Available styles contains terrain")
    func availableStylesContainsTerrain() {
        let manager = MapStyleManager()
        #expect(manager.availableStyles.contains(.terrain))
    }

    @Test("Available styles contains standard")
    func availableStylesContainsStandard() {
        let manager = MapStyleManager()
        #expect(manager.availableStyles.contains(.standard))
    }

    @Test("Available styles count matches all cases")
    func availableStylesCountMatchesAllCases() {
        let manager = MapStyleManager()
        #expect(manager.availableStyles.count == MapStyle.allCases.count)
    }

    // MARK: - Protocol Conformance Tests

    @Test("Manager conforms to MapStyleProviding")
    func managerConformsToMapStyleProviding() {
        let manager = MapStyleManager()
        let _: any MapStyleProviding = manager
    }

    @Test("Protocol methods work through protocol type")
    func protocolMethodsWorkThroughProtocolType() {
        let manager: any MapStyleProviding = MapStyleManager()
        #expect(manager.currentStyle == .standard)
        #expect(!manager.availableStyles.isEmpty)
    }

    // MARK: - Multiple Instance Tests

    @Test("Multiple managers are independent")
    func multipleManagersAreIndependent() {
        let manager1 = MapStyleManager()
        let manager2 = MapStyleManager()

        manager1.setStyle(.terrain)

        #expect(manager1.currentStyle == .terrain)
        #expect(manager2.currentStyle == .standard)
    }

    // MARK: - State Consistency Tests

    @Test("Current style is always in available styles")
    func currentStyleIsAlwaysInAvailableStyles() {
        let manager = MapStyleManager()
        for style in MapStyle.allCases {
            manager.setStyle(style)
            #expect(manager.availableStyles.contains(manager.currentStyle))
        }
    }

    // MARK: - Layer Configuration Tests

    @Test("Default layer configuration has contours enabled")
    func defaultLayerConfigurationHasContoursEnabled() {
        // Use isolated UserDefaults to avoid persisted config from other tests
        let defaults = UserDefaults(suiteName: "test-default-config")!
        defaults.removePersistentDomain(forName: "test-default-config")

        let manager = MapStyleManager(
            styleFileManager: DefaultStyleFileManager(),
            contourProvider: MapTilerContourProvider(),
            userDefaults: defaults
        )
        #expect(manager.layerConfiguration.contoursEnabled == true)
    }

    @Test("Layer configuration can be modified")
    func layerConfigurationCanBeModified() {
        let manager = MapStyleManager()
        manager.layerConfiguration.contoursEnabled = false
        #expect(manager.layerConfiguration.contoursEnabled == false)
    }

    @Test("Download style URL is available for terrain")
    func downloadStyleURLIsAvailableForTerrain() throws {
        let manager = MapStyleManager()
        let url = try manager.downloadStyleURL(for: .terrain)
        #expect(url.pathExtension == "json")
    }

    @Test("Render style URL is available for terrain")
    func renderStyleURLIsAvailableForTerrain() throws {
        let manager = MapStyleManager()
        let url = try manager.renderStyleURL(for: .terrain)
        #expect(url.pathExtension == "json")
    }

    @Test("Render style URL changes when config changes")
    func renderStyleURLChangesWhenConfigChanges() throws {
        // Use isolated UserDefaults to start with known state
        let defaults = UserDefaults(suiteName: "test-render-url-changes")!
        defaults.removePersistentDomain(forName: "test-render-url-changes")

        let manager = MapStyleManager(
            styleFileManager: DefaultStyleFileManager(),
            contourProvider: MapTilerContourProvider(),
            userDefaults: defaults
        )

        // Ensure contours are enabled initially (default state)
        manager.layerConfiguration.contoursEnabled = true
        let url1 = try manager.renderStyleURL(for: .terrain)

        manager.layerConfiguration.contoursEnabled = false
        let url2 = try manager.renderStyleURL(for: .terrain)

        #expect(url1 != url2)
    }

    @Test("Download style URL is stable regardless of config")
    func downloadStyleURLIsStableRegardlessOfConfig() throws {
        let manager = MapStyleManager()

        let url1 = try manager.downloadStyleURL(for: .terrain)

        manager.layerConfiguration.contoursEnabled = false
        let url2 = try manager.downloadStyleURL(for: .terrain)

        #expect(url1 == url2)
    }

    // MARK: - Vector Style Tests (Hypothesis Testing)

    @Test("Vector style renderStyleURL throws when cache is empty")
    func vectorStyleRenderStyleURLThrowsWhenCacheIsEmpty() throws {
        // HYPOTHESIS: For vector styles like .standard, renderStyleURL throws
        // because vectorStyleCache is empty (not pre-fetched via async method)

        // Use a unique temp directory to ensure no cached files interfere
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        let styleFileManager = DefaultStyleFileManager(cacheDirectory: tempDir)
        let manager = MapStyleManager(
            styleFileManager: styleFileManager,
            contourProvider: MapTilerContourProvider()
        )

        // .standard is a vector style (usesRasterTiles == false)
        #expect(MapStyle.standard.usesRasterTiles == false)

        // This should throw because no async fetch has populated vectorStyleCache
        #expect(throws: StyleResolutionError.self) {
            _ = try manager.renderStyleURL(for: .standard)
        }

        // Cleanup
        try? FileManager.default.removeItem(at: tempDir)
    }

    @Test("Vector style currentRenderStyleURL returns nil when cache is empty")
    func vectorStyleCurrentRenderStyleURLReturnsNilWhenCacheIsEmpty() {
        // HYPOTHESIS: currentRenderStyleURL returns nil for vector styles
        // because it uses try? which swallows the error from empty cache

        // Use a unique temp directory to ensure no cached files interfere
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        let styleFileManager = DefaultStyleFileManager(cacheDirectory: tempDir)
        let manager = MapStyleManager(
            styleFileManager: styleFileManager,
            contourProvider: MapTilerContourProvider()
        )
        manager.setStyle(.standard)

        // currentRenderStyleURL should return nil because renderStyleURL throws
        #expect(manager.currentRenderStyleURL == nil)

        // Cleanup
        try? FileManager.default.removeItem(at: tempDir)
    }

    @Test("Raster style renderStyleURL succeeds without async fetch")
    func rasterStyleRenderStyleURLSucceedsWithoutAsyncFetch() throws {
        // Control test: raster styles should work synchronously
        let manager = MapStyleManager()

        // .terrain is a raster style (usesRasterTiles == true)
        #expect(MapStyle.terrain.usesRasterTiles == true)

        // This should succeed because raster styles don't need vectorStyleCache
        let url = try manager.renderStyleURL(for: .terrain)
        #expect(url.pathExtension == "json")
    }

    // MARK: - URL File Existence Tests

    @Test("Download style URL points to existing file")
    func downloadStyleURLPointsToExistingFile() throws {
        let manager = MapStyleManager()
        let url = try manager.downloadStyleURL(for: .terrain)

        #expect(url.isFileURL)
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    @Test("Render style URL points to existing file")
    func renderStyleURLPointsToExistingFile() throws {
        let manager = MapStyleManager()
        let url = try manager.renderStyleURL(for: .terrain)

        #expect(url.isFileURL)
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    @Test("Generated style file contains valid JSON")
    func generatedStyleFileContainsValidJSON() throws {
        let manager = MapStyleManager()
        let url = try manager.renderStyleURL(for: .terrain)

        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data)

        #expect(json is [String: Any])
    }

    @Test("Download style URL works for all raster styles")
    func downloadStyleURLWorksForAllRasterStyles() throws {
        let manager = MapStyleManager()

        for style in MapStyle.allCases where style.usesRasterTiles {
            let url = try manager.downloadStyleURL(for: style)
            #expect(url.pathExtension == "json")
            #expect(FileManager.default.fileExists(atPath: url.path))
        }
    }

    @Test("Render style URL works for all raster styles")
    func renderStyleURLWorksForAllRasterStyles() throws {
        let manager = MapStyleManager()

        for style in MapStyle.allCases where style.usesRasterTiles {
            let url = try manager.renderStyleURL(for: style)
            #expect(url.pathExtension == "json")
            #expect(FileManager.default.fileExists(atPath: url.path))
        }
    }
}

// MARK: - Mock Tests

@Suite("MapStyleProviding Protocol Tests")
struct MapStyleProvidingTests {
    // Tests use MockMapStyleProvider from MapOutCloneUnitTests/Mocks/MockMapStyleProvider.swift

    @Test("Mock can be created conforming to protocol")
    func mockCanBeCreated() {
        let mock = MockMapStyleProvider()
        let _: any MapStyleProviding = mock
    }

    @Test("Mock tracks setStyle calls")
    func mockTracksSetStyleCalls() {
        let mock = MockMapStyleProvider()
        #expect(mock.setStyleCallCount == 0)

        mock.setStyle(.terrain)
        #expect(mock.setStyleCallCount == 1)

        mock.setStyle(.standard)
        #expect(mock.setStyleCallCount == 2)
    }

    @Test("Mock can have custom available styles")
    func mockCanHaveCustomAvailableStyles() {
        let mock = MockMapStyleProvider()
        mock.availableStyles = [.terrain]
        #expect(mock.availableStyles == [.terrain])
    }

    @Test("Protocol enables dependency injection")
    func protocolEnablesDependencyInjection() {
        func configureMap(with provider: any MapStyleProviding) -> MapStyle {
            provider.currentStyle
        }

        let realManager = MapStyleManager()
        let mockProvider = MockMapStyleProvider()
        mockProvider.setStyle(.standard)

        // Both can be used interchangeably
        #expect(configureMap(with: realManager) == .standard)
        #expect(configureMap(with: mockProvider) == .standard)
    }
}
