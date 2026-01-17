# Style Architecture Refactor Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Refactor style management to separate download styles (all sources) from render styles (user-configurable layer visibility), making all components testable via dependency injection.

**Architecture:** MapStyleManager becomes the central coordinator, owning layer configuration and providing both download URLs (for OfflineManager) and render URLs (for MapView). StyleFileManager handles file lifecycle with stable cache keys. Static enums become injectable protocols.

**Tech Stack:** Swift, SwiftUI @Observable, Apple Testing framework, MapLibre Native

---

## Task 1: Create MapLayerConfiguration Model

**Files:**
- Create: `MapOutClone/Domain/Models/MapLayerConfiguration.swift`
- Test: `MapOutCloneUnitTests/MapLayerConfigurationTests.swift`

**Step 1: Write the failing test**

```swift
import Foundation
import Testing

@Suite("MapLayerConfiguration Tests")
struct MapLayerConfigurationTests {
    @Test("Default configuration has contours enabled")
    func defaultConfigurationHasContoursEnabled() {
        let config = MapLayerConfiguration()
        #expect(config.contoursEnabled == true)
    }

    @Test("Default configuration has hillshade enabled")
    func defaultConfigurationHasHillshadeEnabled() {
        let config = MapLayerConfiguration()
        #expect(config.hillshadeEnabled == true)
    }

    @Test("Cache key reflects contours state")
    func cacheKeyReflectsContoursState() {
        var config = MapLayerConfiguration()
        let enabledKey = config.cacheKey

        config.contoursEnabled = false
        let disabledKey = config.cacheKey

        #expect(enabledKey != disabledKey)
        #expect(enabledKey.contains("c1"))
        #expect(disabledKey.contains("c0"))
    }

    @Test("Cache key reflects hillshade state")
    func cacheKeyReflectsHillshadeState() {
        var config = MapLayerConfiguration()
        let enabledKey = config.cacheKey

        config.hillshadeEnabled = false
        let disabledKey = config.cacheKey

        #expect(enabledKey != disabledKey)
        #expect(enabledKey.contains("h1"))
        #expect(disabledKey.contains("h0"))
    }

    @Test("Configuration is Equatable")
    func configurationIsEquatable() {
        let config1 = MapLayerConfiguration()
        var config2 = MapLayerConfiguration()

        #expect(config1 == config2)

        config2.contoursEnabled = false
        #expect(config1 != config2)
    }

    @Test("Configuration is Hashable")
    func configurationIsHashable() {
        let config1 = MapLayerConfiguration()
        var config2 = MapLayerConfiguration()
        config2.contoursEnabled = false

        var set: Set<MapLayerConfiguration> = []
        set.insert(config1)
        set.insert(config2)

        #expect(set.count == 2)
    }

    @Test("Configuration is Codable")
    func configurationIsCodable() throws {
        var original = MapLayerConfiguration()
        original.contoursEnabled = false
        original.hillshadeEnabled = true

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MapLayerConfiguration.self, from: encoded)

        #expect(decoded == original)
    }
}
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/MapLayerConfigurationTests 2>&1 | tail -20`

Expected: FAIL with "Cannot find 'MapLayerConfiguration' in scope"

**Step 3: Write minimal implementation**

```swift
import Foundation

/// User preferences for which map layers to display.
///
/// This configuration controls layer visibility at render time, not which
/// tiles are downloaded. Download styles always include all sources.
struct MapLayerConfiguration: Equatable, Hashable, Codable {
    /// Whether contour lines are visible on the map.
    var contoursEnabled: Bool = true

    /// Whether hillshade terrain shading is visible.
    var hillshadeEnabled: Bool = true

    /// A stable string key for caching style files per configuration.
    ///
    /// Format: "c{0|1}_h{0|1}" where 1=enabled, 0=disabled.
    var cacheKey: String {
        "c\(contoursEnabled ? 1 : 0)_h\(hillshadeEnabled ? 1 : 0)"
    }
}
```

**Step 4: Run test to verify it passes**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/MapLayerConfigurationTests 2>&1 | tail -20`

Expected: PASS

**Step 5: Commit**

```bash
git add MapOutClone/Domain/Models/MapLayerConfiguration.swift MapOutCloneUnitTests/MapLayerConfigurationTests.swift
git commit -m "feat: add MapLayerConfiguration for user layer preferences"
```

---

## Task 2: Create FileManaging Protocol

**Files:**
- Create: `MapOutClone/Domain/Protocols/FileManaging.swift`
- Test: `MapOutCloneUnitTests/Mocks/MockFileManager.swift`

**Step 1: Write the protocol and mock**

```swift
// MapOutClone/Domain/Protocols/FileManaging.swift
import Foundation

/// Abstracts file system operations for testability.
protocol FileManaging {
    /// Returns true if a file exists at the given path.
    func fileExists(atPath path: String) -> Bool

    /// Creates a directory at the specified URL.
    func createDirectory(at url: URL, withIntermediateDirectories: Bool, attributes: [FileAttributeKey: Any]?) throws

    /// Removes the item at the specified URL.
    func removeItem(at url: URL) throws

    /// The temporary directory for the current user.
    var temporaryDirectory: URL { get }

    /// Returns URLs for the specified directory in the specified domains.
    func urls(for directory: FileManager.SearchPathDirectory, in domainMask: FileManager.SearchPathDomainMask) -> [URL]
}

extension FileManager: FileManaging {}
```

```swift
// MapOutCloneUnitTests/Mocks/MockFileManager.swift
import Foundation

/// Mock file manager for testing without real file system access.
final class MockFileManager: FileManaging {
    /// Paths that are considered to exist.
    var existingPaths: Set<String> = []

    /// Files that have been "written" (tracked by path).
    var writtenFiles: [String: Data] = [:]

    /// Directories that have been created.
    var createdDirectories: [URL] = []

    /// Items that have been removed.
    var removedItems: [URL] = []

    /// Custom temporary directory URL for testing.
    var mockTemporaryDirectory: URL = URL(fileURLWithPath: "/tmp/mock")

    /// Custom cache directory URL for testing.
    var mockCacheDirectory: URL = URL(fileURLWithPath: "/mock/caches")

    func fileExists(atPath path: String) -> Bool {
        existingPaths.contains(path)
    }

    func createDirectory(at url: URL, withIntermediateDirectories: Bool, attributes: [FileAttributeKey: Any]?) throws {
        createdDirectories.append(url)
    }

    func removeItem(at url: URL) throws {
        removedItems.append(url)
        existingPaths.remove(url.path)
    }

    var temporaryDirectory: URL {
        mockTemporaryDirectory
    }

    func urls(for directory: FileManager.SearchPathDirectory, in domainMask: FileManager.SearchPathDomainMask) -> [URL] {
        switch directory {
        case .cachesDirectory:
            return [mockCacheDirectory]
        default:
            return []
        }
    }
}
```

**Step 2: Verify protocol compiles**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -10`

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add MapOutClone/Domain/Protocols/FileManaging.swift MapOutCloneUnitTests/Mocks/MockFileManager.swift
git commit -m "feat: add FileManaging protocol for testable file operations"
```

---

## Task 3: Create BundleProviding Protocol

**Files:**
- Create: `MapOutClone/Domain/Protocols/BundleProviding.swift`
- Create: `MapOutCloneUnitTests/Mocks/MockBundle.swift`

**Step 1: Write the protocol and mock**

```swift
// MapOutClone/Domain/Protocols/BundleProviding.swift
import Foundation

/// Abstracts bundle resource access for testability.
protocol BundleProviding {
    /// Returns the URL for a resource in the bundle.
    func url(forResource name: String?, withExtension ext: String?) -> URL?
}

extension Bundle: BundleProviding {}
```

```swift
// MapOutCloneUnitTests/Mocks/MockBundle.swift
import Foundation

/// Mock bundle for testing without real bundle resources.
final class MockBundle: BundleProviding {
    /// Maps resource names to URLs.
    var mockResources: [String: URL] = [:]

    func url(forResource name: String?, withExtension ext: String?) -> URL? {
        guard let name else { return nil }
        let key = ext.map { "\(name).\($0)" } ?? name
        return mockResources[key]
    }

    /// Convenience to add a mock resource.
    func addMockResource(name: String, extension ext: String?, url: URL) {
        let key = ext.map { "\(name).\($0)" } ?? name
        mockResources[key] = url
    }
}
```

**Step 2: Verify protocol compiles**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -10`

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add MapOutClone/Domain/Protocols/BundleProviding.swift MapOutCloneUnitTests/Mocks/MockBundle.swift
git commit -m "feat: add BundleProviding protocol for testable bundle access"
```

---

## Task 4: Create StyleFileManaging Protocol and Implementation

**Files:**
- Create: `MapOutClone/Domain/Protocols/StyleFileManaging.swift`
- Create: `MapOutClone/Domain/Services/StyleFileManager.swift`
- Test: `MapOutCloneUnitTests/StyleFileManagerTests.swift`

**Step 1: Write the failing test**

```swift
import Foundation
import Testing

@Suite("StyleFileManager Tests")
struct StyleFileManagerTests {
    // MARK: - Setup

    func makeSUT() -> (manager: DefaultStyleFileManager, fileManager: MockFileManager) {
        let mockFileManager = MockFileManager()
        let manager = DefaultStyleFileManager(fileManager: mockFileManager)
        return (manager, mockFileManager)
    }

    // MARK: - Download Style URL Tests

    @Test("Download style URL uses stable filename without config hash")
    func downloadStyleURLUsesStableFilename() throws {
        let (sut, _) = makeSUT()

        let url = try sut.downloadStyleURL(for: .terrain) { Data() }

        #expect(url.lastPathComponent.contains("terrain"))
        #expect(url.lastPathComponent.contains("download"))
        #expect(!url.lastPathComponent.contains("c1")) // No config hash
    }

    @Test("Download style URL returns cached file if exists")
    func downloadStyleURLReturnsCachedFile() throws {
        let (sut, mockFileManager) = makeSUT()
        let expectedPath = mockFileManager.mockCacheDirectory
            .appendingPathComponent("styles")
            .appendingPathComponent("terrain_download_v1.json")
        mockFileManager.existingPaths.insert(expectedPath.path)

        var generatorCalled = false
        let url = try sut.downloadStyleURL(for: .terrain) {
            generatorCalled = true
            return Data()
        }

        #expect(!generatorCalled, "Should not call generator for cached file")
        #expect(url == expectedPath)
    }

    // MARK: - Render Style URL Tests

    @Test("Render style URL includes config hash")
    func renderStyleURLIncludesConfigHash() throws {
        let (sut, _) = makeSUT()
        let config = MapLayerConfiguration()

        let url = try sut.renderStyleURL(for: .terrain, configuration: config) { Data() }

        #expect(url.lastPathComponent.contains(config.cacheKey))
    }

    @Test("Different configs produce different URLs")
    func differentConfigsProduceDifferentURLs() throws {
        let (sut, _) = makeSUT()
        var config1 = MapLayerConfiguration()
        var config2 = MapLayerConfiguration()
        config2.contoursEnabled = false

        let url1 = try sut.renderStyleURL(for: .terrain, configuration: config1) { Data() }
        let url2 = try sut.renderStyleURL(for: .terrain, configuration: config2) { Data() }

        #expect(url1 != url2)
    }

    // MARK: - Cache Invalidation Tests

    @Test("Invalidate removes cached file")
    func invalidateRemovesCachedFile() throws {
        let (sut, mockFileManager) = makeSUT()
        let config = MapLayerConfiguration()

        // Simulate existing cached file
        let cachedPath = mockFileManager.mockCacheDirectory
            .appendingPathComponent("styles")
            .appendingPathComponent("terrain_render_c1_h1_v1.json")
        mockFileManager.existingPaths.insert(cachedPath.path)

        try sut.invalidateRenderStyle(for: .terrain, configuration: config)

        #expect(mockFileManager.removedItems.contains(cachedPath))
    }
}
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/StyleFileManagerTests 2>&1 | tail -20`

Expected: FAIL with "Cannot find 'DefaultStyleFileManager' in scope"

**Step 3: Write minimal implementation**

```swift
// MapOutClone/Domain/Protocols/StyleFileManaging.swift
import Foundation

/// Manages style JSON file lifecycle with stable cache keys.
protocol StyleFileManaging {
    /// Returns the URL for a download style, generating if needed.
    ///
    /// Download styles include all sources and don't vary by configuration.
    func downloadStyleURL(for style: MapStyle, generator: () throws -> Data) throws -> URL

    /// Returns the URL for a render style, generating if needed.
    ///
    /// Render styles vary by configuration (layer visibility).
    func renderStyleURL(for style: MapStyle, configuration: MapLayerConfiguration, generator: () throws -> Data) throws -> URL

    /// Invalidates the cached render style for a given configuration.
    func invalidateRenderStyle(for style: MapStyle, configuration: MapLayerConfiguration) throws

    /// Clears all cached style files.
    func clearAll() throws
}
```

```swift
// MapOutClone/Domain/Services/StyleFileManager.swift
import Foundation

/// Default implementation of style file management.
///
/// Generates stable filenames based on style, purpose, and configuration.
/// Caches files lazily and validates before returning.
final class DefaultStyleFileManager: StyleFileManaging {
    private let fileManager: FileManaging
    private let cacheDirectory: URL

    /// Current schema version. Bump to invalidate all cached styles.
    private static let schemaVersion = 1

    /// Creates a style file manager.
    ///
    /// - Parameters:
    ///   - fileManager: File manager for file operations.
    ///   - cacheDirectory: Optional custom cache directory.
    init(
        fileManager: FileManaging = FileManager.default,
        cacheDirectory: URL? = nil
    ) {
        self.fileManager = fileManager
        self.cacheDirectory = cacheDirectory ??
            fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first!
                .appendingPathComponent("styles")
    }

    func downloadStyleURL(for style: MapStyle, generator: () throws -> Data) throws -> URL {
        let filename = "\(style.rawValue)_download_v\(Self.schemaVersion).json"
        return try styleURL(filename: filename, generator: generator)
    }

    func renderStyleURL(
        for style: MapStyle,
        configuration: MapLayerConfiguration,
        generator: () throws -> Data
    ) throws -> URL {
        let filename = "\(style.rawValue)_render_\(configuration.cacheKey)_v\(Self.schemaVersion).json"
        return try styleURL(filename: filename, generator: generator)
    }

    func invalidateRenderStyle(for style: MapStyle, configuration: MapLayerConfiguration) throws {
        let filename = "\(style.rawValue)_render_\(configuration.cacheKey)_v\(Self.schemaVersion).json"
        let url = cacheDirectory.appendingPathComponent(filename)
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
    }

    func clearAll() throws {
        if fileManager.fileExists(atPath: cacheDirectory.path) {
            try fileManager.removeItem(at: cacheDirectory)
        }
    }

    // MARK: - Private

    private func styleURL(filename: String, generator: () throws -> Data) throws -> URL {
        let url = cacheDirectory.appendingPathComponent(filename)

        // Return cached if exists
        if fileManager.fileExists(atPath: url.path) {
            return url
        }

        // Ensure directory exists
        try fileManager.createDirectory(
            at: cacheDirectory,
            withIntermediateDirectories: true,
            attributes: nil
        )

        // Generate and write
        let data = try generator()
        try data.write(to: url, options: .atomic)

        return url
    }
}
```

**Step 4: Run test to verify it passes**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/StyleFileManagerTests 2>&1 | tail -20`

Expected: PASS

**Step 5: Commit**

```bash
git add MapOutClone/Domain/Protocols/StyleFileManaging.swift MapOutClone/Domain/Services/StyleFileManager.swift MapOutCloneUnitTests/StyleFileManagerTests.swift
git commit -m "feat: add StyleFileManager for style file lifecycle management"
```

---

## Task 5: Add Download/Render Methods to StyleJSONBuilder

**Files:**
- Modify: `MapOutClone/Domain/Services/StyleBuilders/StyleJSONBuilder.swift`
- Modify: `MapOutCloneUnitTests/StyleJSONBuilderTests.swift`

**Step 1: Write the failing tests**

Add to `StyleJSONBuilderTests.swift`:

```swift
// MARK: - Download Style Tests

@Test("Download style includes all sources")
func downloadStyleIncludesAllSources() throws {
    let contourProvider = MapTilerContourProvider()
    let data = try StyleJSONBuilder.buildDownloadStyle(
        for: .terrain,
        tileURL: "https://example.com/{z}/{x}/{y}.png",
        contourProvider: contourProvider
    )

    let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    let sources = json["sources"] as! [String: Any]

    #expect(sources[SourceID.rasterTiles.identifier] != nil)
    #expect(sources[SourceID.contours.identifier] != nil)
}

@Test("Download style includes all layers")
func downloadStyleIncludesAllLayers() throws {
    let contourProvider = MapTilerContourProvider()
    let data = try StyleJSONBuilder.buildDownloadStyle(
        for: .terrain,
        tileURL: "https://example.com/{z}/{x}/{y}.png",
        contourProvider: contourProvider
    )

    let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    let layers = json["layers"] as! [[String: Any]]
    let layerIDs = layers.compactMap { $0["id"] as? String }

    #expect(layerIDs.contains(LayerID.contour.identifier))
    #expect(layerIDs.contains(LayerID.contourIndex.identifier))
    #expect(layerIDs.contains(LayerID.contourLabel.identifier))
}

// MARK: - Render Style Tests

@Test("Render style excludes contour layers when disabled")
func renderStyleExcludesContourLayersWhenDisabled() throws {
    let contourProvider = MapTilerContourProvider()
    var config = MapLayerConfiguration()
    config.contoursEnabled = false

    let data = try StyleJSONBuilder.buildRenderStyle(
        for: .terrain,
        tileURL: "https://example.com/{z}/{x}/{y}.png",
        configuration: config,
        contourProvider: contourProvider
    )

    let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    let layers = json["layers"] as! [[String: Any]]
    let layerIDs = layers.compactMap { $0["id"] as? String }

    #expect(!layerIDs.contains(LayerID.contour.identifier))
    #expect(!layerIDs.contains(LayerID.contourIndex.identifier))
    #expect(!layerIDs.contains(LayerID.contourLabel.identifier))
}

@Test("Render style includes contour source even when layers disabled")
func renderStyleIncludesContourSourceEvenWhenLayersDisabled() throws {
    let contourProvider = MapTilerContourProvider()
    var config = MapLayerConfiguration()
    config.contoursEnabled = false

    let data = try StyleJSONBuilder.buildRenderStyle(
        for: .terrain,
        tileURL: "https://example.com/{z}/{x}/{y}.png",
        configuration: config,
        contourProvider: contourProvider
    )

    let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    let sources = json["sources"] as! [String: Any]

    // Source must exist so tiles can be found in cache
    #expect(sources[SourceID.contours.identifier] != nil)
}

@Test("Render style includes contour layers when enabled")
func renderStyleIncludesContourLayersWhenEnabled() throws {
    let contourProvider = MapTilerContourProvider()
    var config = MapLayerConfiguration()
    config.contoursEnabled = true

    let data = try StyleJSONBuilder.buildRenderStyle(
        for: .terrain,
        tileURL: "https://example.com/{z}/{x}/{y}.png",
        configuration: config,
        contourProvider: contourProvider
    )

    let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    let layers = json["layers"] as! [[String: Any]]
    let layerIDs = layers.compactMap { $0["id"] as? String }

    #expect(layerIDs.contains(LayerID.contour.identifier))
}
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/StyleJSONBuilderTests 2>&1 | tail -30`

Expected: FAIL with "Type 'StyleJSONBuilder' has no member 'buildDownloadStyle'"

**Step 3: Add the implementation**

Add to `StyleJSONBuilder.swift`:

```swift
// MARK: - Download Style (All Sources)

/// Creates a complete style with ALL sources and layers for downloading.
///
/// This style is used for offline downloads to ensure all tile types are cached.
/// The configuration doesn't affect this style - all layers are included.
///
/// - Parameters:
///   - style: The map style (determines base layer type).
///   - tileURL: The raster tile URL template (for terrain style).
///   - contourProvider: The contour tile provider.
/// - Returns: The style JSON as Data.
/// - Throws: If JSON serialization fails.
static func buildDownloadStyle(
    for style: MapStyle,
    tileURL: String,
    contourProvider: ContourTileProviding
) throws -> Data {
    // Download style always includes everything
    try buildRasterStyle(
        tileURL: tileURL,
        name: "\(style.rawValue)_download",
        includeContours: true,
        contourProvider: contourProvider
    )
}

// MARK: - Render Style (Configurable Layers)

/// Creates a style with configurable layer visibility for rendering.
///
/// Sources are always included (for cache hits), but layers are filtered
/// based on the configuration.
///
/// - Parameters:
///   - style: The map style.
///   - tileURL: The raster tile URL template.
///   - configuration: The layer visibility configuration.
///   - contourProvider: The contour tile provider.
/// - Returns: The style JSON as Data.
/// - Throws: If JSON serialization fails.
static func buildRenderStyle(
    for style: MapStyle,
    tileURL: String,
    configuration: MapLayerConfiguration,
    contourProvider: ContourTileProviding
) throws -> Data {
    var sources: [String: Any] = [
        SourceID.rasterTiles.identifier: [
            "type": "raster",
            "tiles": [tileURL],
            "tileSize": 256,
            "minzoom": 0,
            "maxzoom": 17,
        ],
        // Always include contour source for cache hits
        SourceID.contours.identifier: contourSourceJSON(using: contourProvider),
    ]

    var layers: [[String: Any]] = [
        [
            "id": "raster-layer",
            "type": "raster",
            "source": SourceID.rasterTiles.identifier,
            "minzoom": 0,
            "maxzoom": 22,
        ],
    ]

    // Only add contour layers if enabled
    if configuration.contoursEnabled {
        layers.append(contentsOf: contourLayersJSON(using: contourProvider))
    }

    let styleDict: [String: Any] = [
        "version": 8,
        "name": "\(style.rawValue)_render",
        "sources": sources,
        "layers": layers,
    ]

    return try JSONSerialization.data(
        withJSONObject: styleDict,
        options: [.prettyPrinted, .sortedKeys]
    )
}
```

**Step 4: Run test to verify it passes**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/StyleJSONBuilderTests 2>&1 | tail -20`

Expected: PASS

**Step 5: Commit**

```bash
git add MapOutClone/Domain/Services/StyleBuilders/StyleJSONBuilder.swift MapOutCloneUnitTests/StyleJSONBuilderTests.swift
git commit -m "feat: add buildDownloadStyle and buildRenderStyle to StyleJSONBuilder"
```

---

## Task 6: Expand MapStyleManager with Layer Configuration

**Files:**
- Modify: `MapOutClone/ViewModels/MapStyleManager.swift`
- Modify: `MapOutCloneUnitTests/MapStyleManagerTests.swift`

**Step 1: Write the failing tests**

Add to `MapStyleManagerTests.swift`:

```swift
// MARK: - Layer Configuration Tests

@Test("Default layer configuration has contours enabled")
func defaultLayerConfigurationHasContoursEnabled() {
    let manager = MapStyleManager()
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
    let manager = MapStyleManager()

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
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/MapStyleManagerTests 2>&1 | tail -30`

Expected: FAIL with "Value of type 'MapStyleManager' has no member 'layerConfiguration'"

**Step 3: Update implementation**

```swift
import Foundation

/// Manages the current map style selection and layer configuration.
///
/// Provides observable state for SwiftUI and resolves style URLs for
/// both downloads (all sources) and rendering (configurable layers).
@Observable
final class MapStyleManager: MapStyleProviding {
    // MARK: - Style Selection

    private(set) var currentStyle: MapStyle = .standard

    var availableStyles: [MapStyle] {
        MapStyle.allCases
    }

    func setStyle(_ style: MapStyle) {
        currentStyle = style
    }

    // MARK: - Layer Configuration

    /// User preferences for layer visibility.
    ///
    /// Changes to this configuration trigger SwiftUI updates and
    /// cause render style URLs to be regenerated.
    var layerConfiguration: MapLayerConfiguration = .init()

    // MARK: - Dependencies

    private let styleFileManager: StyleFileManaging
    private let contourProvider: ContourTileProviding

    // MARK: - Initialization

    /// Creates a style manager with default dependencies.
    init() {
        self.styleFileManager = DefaultStyleFileManager()
        self.contourProvider = MapTilerContourProvider()
    }

    /// Creates a style manager with injected dependencies for testing.
    init(styleFileManager: StyleFileManaging, contourProvider: ContourTileProviding) {
        self.styleFileManager = styleFileManager
        self.contourProvider = contourProvider
    }

    // MARK: - Style URLs

    /// Returns the download style URL for the given style.
    ///
    /// Download styles include ALL sources and layers regardless of
    /// layer configuration. Use this for OfflineManager downloads.
    func downloadStyleURL(for style: MapStyle) throws -> URL {
        try styleFileManager.downloadStyleURL(for: style) {
            try generateDownloadStyleData(for: style)
        }
    }

    /// Returns the render style URL for the given style.
    ///
    /// Render styles respect the current layer configuration.
    /// Use this for MapView display.
    func renderStyleURL(for style: MapStyle) throws -> URL {
        try styleFileManager.renderStyleURL(for: style, configuration: layerConfiguration) {
            try generateRenderStyleData(for: style)
        }
    }

    /// Convenience: render style URL for current style.
    var currentRenderStyleURL: URL? {
        try? renderStyleURL(for: currentStyle)
    }

    // MARK: - Private

    private func generateDownloadStyleData(for style: MapStyle) throws -> Data {
        guard let tileURL = style.tileURL else {
            throw StyleResolutionError.missingTileURL(style: style)
        }
        return try StyleJSONBuilder.buildDownloadStyle(
            for: style,
            tileURL: tileURL,
            contourProvider: contourProvider
        )
    }

    private func generateRenderStyleData(for style: MapStyle) throws -> Data {
        guard let tileURL = style.tileURL else {
            throw StyleResolutionError.missingTileURL(style: style)
        }
        return try StyleJSONBuilder.buildRenderStyle(
            for: style,
            tileURL: tileURL,
            configuration: layerConfiguration,
            contourProvider: contourProvider
        )
    }
}
```

**Step 4: Run test to verify it passes**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/MapStyleManagerTests 2>&1 | tail -20`

Expected: PASS

**Step 5: Commit**

```bash
git add MapOutClone/ViewModels/MapStyleManager.swift MapOutCloneUnitTests/MapStyleManagerTests.swift
git commit -m "feat: expand MapStyleManager with layer configuration and style URLs"
```

---

## Task 7: Update OfflineManager to Use Download Style URL

**Files:**
- Modify: `MapOutClone/ViewModels/OfflineManager.swift`
- Modify: `MapOutCloneUnitTests/DownloadModeEnforcementTests.swift` (if affected)

**Step 1: Identify changes needed**

The OfflineManager currently has `styleProviderFactory: (MapStyle) -> StyleProviding`. This needs to change to use `MapStyleManager.downloadStyleURL(for:)` instead.

**Step 2: Update OfflineManager**

Replace the `styleProviderFactory` with a reference to `MapStyleManager`:

```swift
// In OfflineManager.swift

// Change this:
private let styleProviderFactory: (MapStyle) -> StyleProviding

// To this:
private let styleManager: MapStyleManager

// Update init:
init(
    regionRepository: OfflineRegionRepository = FileOfflineRegionRepository(),
    networkPolicy: NetworkBlockingPolicy = OfflineNetworkBlocker.shared,
    styleManager: MapStyleManager
) {
    self.regionRepository = regionRepository
    self.networkPolicy = networkPolicy
    self.styleManager = styleManager
    // ...
}

// Update downloadRegion:
func downloadRegion(_ region: OfflineRegion) async throws {
    // ...
    let styleURL: URL
    do {
        styleURL = try styleManager.downloadStyleURL(for: region.style)
    } catch {
        throw OfflineError.downloadFailed("Failed to get style URL: \(error)")
    }
    // ...
}
```

**Step 3: Update DIContainer**

```swift
// In DIContainer.swift

lazy var offlineManager: OfflineManager = .init(
    regionRepository: offlineRegionRepository,
    networkPolicy: networkBlockingPolicy,
    styleManager: styleManager  // Pass the manager directly
)
```

**Step 4: Run all unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test 2>&1 | tail -30`

Expected: PASS

**Step 5: Commit**

```bash
git add MapOutClone/ViewModels/OfflineManager.swift MapOutClone/DI/DIContainer.swift
git commit -m "refactor: update OfflineManager to use MapStyleManager.downloadStyleURL"
```

---

## Task 8: Update MapView to Use Render Style URL

**Files:**
- Modify: `MapOutClone/MapView.swift`

**Step 1: Update MapView to use render style**

```swift
// In MapView.swift

// Remove styleProviderFactory, just use styleManager
struct MapView: UIViewRepresentable {
    @Bindable var styleManager: MapStyleManager
    // Remove: var styleProviderFactory: (MapStyle) -> StyleProviding

    // In updateUIView or Coordinator:
    func updateStyle(on mapView: MLNMapView) {
        guard let styleURL = styleManager.currentRenderStyleURL else { return }
        if mapView.styleURL != styleURL {
            mapView.styleURL = styleURL
        }
    }
}
```

**Step 2: Update DIContainer preview**

```swift
// Remove styleProviderFactory from MapView initialization
MapView(styleManager: container.styleManager)
```

**Step 3: Build and run**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git add MapOutClone/MapView.swift
git commit -m "refactor: update MapView to use MapStyleManager.renderStyleURL"
```

---

## Task 9: Delete Obsolete Files

**Files:**
- Delete: `MapOutClone/Domain/Services/StyleProvider.swift`
- Delete: `MapOutClone/Domain/Protocols/StyleProviding.swift`
- Delete: `MapOutClone/Domain/Services/StyleBuilders/OfflineStyleStatusProvider.swift`
- Delete: `MapOutClone/Domain/Protocols/OfflineStyleStatusProviding.swift`
- Delete: `MapOutClone/Domain/Models/OfflineStyleStatus.swift`
- Delete: `MapOutCloneUnitTests/StyleProviderTests.swift`
- Delete: `MapOutCloneUnitTests/OfflineStyleStatusProviderTests.swift`

**Step 1: Remove files and update Xcode project**

```bash
# Remove from git
git rm MapOutClone/Domain/Services/StyleProvider.swift
git rm MapOutClone/Domain/Protocols/StyleProviding.swift
git rm MapOutClone/Domain/Services/StyleBuilders/OfflineStyleStatusProvider.swift
git rm MapOutClone/Domain/Protocols/OfflineStyleStatusProviding.swift
git rm MapOutClone/Domain/Models/OfflineStyleStatus.swift
git rm MapOutCloneUnitTests/StyleProviderTests.swift
git rm MapOutCloneUnitTests/OfflineStyleStatusProviderTests.swift
```

**Step 2: Verify build still works**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 3: Run all tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test 2>&1 | tail -20`

Expected: PASS

**Step 4: Commit**

```bash
git commit -m "refactor: remove obsolete StyleProvider and OfflineStyleStatus files"
```

---

## Task 10: Final Integration Test and Cleanup

**Step 1: Run pre-commit hooks**

```bash
lefthook run pre-commit --all-files
```

Expected: All checks pass

**Step 2: Run full test suite**

```bash
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Expected: All tests pass

**Step 3: Manual verification**

1. Build and run app in simulator
2. Verify map loads with terrain style
3. Verify contour lines are visible (default config)
4. (Future) Toggle contour visibility and verify update

**Step 4: Final commit**

```bash
git add -A
git commit -m "chore: style architecture refactor complete"
```

---

## Summary

| Task | Description | Files |
|------|-------------|-------|
| 1 | MapLayerConfiguration model | NEW: Model + Tests |
| 2 | FileManaging protocol | NEW: Protocol + Mock |
| 3 | BundleProviding protocol | NEW: Protocol + Mock |
| 4 | StyleFileManager | NEW: Protocol + Impl + Tests |
| 5 | StyleJSONBuilder download/render | MODIFY: Add methods |
| 6 | MapStyleManager expansion | MODIFY: Add config + URLs |
| 7 | OfflineManager update | MODIFY: Use download URL |
| 8 | MapView update | MODIFY: Use render URL |
| 9 | Delete obsolete files | DELETE: 7 files |
| 10 | Final integration | Verify all works |
