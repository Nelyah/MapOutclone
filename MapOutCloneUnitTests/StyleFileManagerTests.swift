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
            .appendingPathComponent("terrain_download_v5.json")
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

    @Test("Render style URL includes deterministic bundle hash suffix")
    func renderStyleURLIncludesDeterministicBundleHash() throws {
        let (sut, _) = makeSUT()
        let config = MapLayerConfiguration()

        let url = try sut.renderStyleURL(for: .terrain, configuration: config) { Data() }

        #expect(url.lastPathComponent.contains("_b"))
        #expect(url.lastPathComponent.hasSuffix(".json"))
    }

    @Test("Different configs produce different URLs")
    func differentConfigsProduceDifferentURLs() throws {
        let (sut, _) = makeSUT()
        let config1 = MapLayerConfiguration()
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

        // Simulate existing cached file using dynamic cache key
        // Filename includes bundle hash for cache invalidation on app reinstall
        let bundleHash = BundledTilesConfig.bundlePathHash
        let cachedPath = mockFileManager.mockCacheDirectory
            .appendingPathComponent("styles")
            .appendingPathComponent("terrain_render_\(config.cacheKey)_v5_b\(bundleHash).json")
        mockFileManager.existingPaths.insert(cachedPath.path)

        try sut.invalidateRenderStyle(for: .terrain, configuration: config)

        #expect(mockFileManager.removedItems.contains(cachedPath))
    }
}
