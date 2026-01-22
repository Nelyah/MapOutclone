import Foundation

/// Mock style file manager for testing.
///
/// Always returns a simple file URL without actually writing files.
/// Useful for testing components that depend on StyleFileManaging.
final class MockStyleFileManager: StyleFileManaging {
    /// Tracks calls to downloadStyleURL.
    var downloadStyleURLCallCount = 0

    /// Tracks calls to renderStyleURL.
    var renderStyleURLCallCount = 0

    /// Tracks calls to invalidateRenderStyle.
    var invalidateRenderStyleCallCount = 0

    /// Tracks calls to clearAll.
    var clearAllCallCount = 0

    /// Error to throw on next call, if set.
    var errorToThrow: Error?

    /// Base URL for generated style files.
    private let baseURL: URL

    init(baseURL: URL = FileManager.default.temporaryDirectory) {
        self.baseURL = baseURL
    }

    func downloadStyleURL(
        for style: MapStyle,
        generator: () throws -> Data
    ) throws -> URL {
        downloadStyleURLCallCount += 1
        if let error = errorToThrow {
            throw error
        }
        // Generate the data but don't persist it
        _ = try generator()
        return baseURL.appendingPathComponent("\(style.rawValue)_download.json")
    }

    func renderStyleURL(
        for style: MapStyle,
        configuration: MapLayerConfiguration,
        generator: () throws -> Data
    ) throws -> URL {
        renderStyleURLCallCount += 1
        if let error = errorToThrow {
            throw error
        }
        // Generate the data but don't persist it
        _ = try generator()
        return baseURL.appendingPathComponent("\(style.rawValue)_\(configuration.cacheKey).json")
    }

    func invalidateRenderStyle(for _: MapStyle, configuration _: MapLayerConfiguration) throws {
        invalidateRenderStyleCallCount += 1
        if let error = errorToThrow {
            throw error
        }
    }

    func clearAll() throws {
        clearAllCallCount += 1
        if let error = errorToThrow {
            throw error
        }
    }
}
