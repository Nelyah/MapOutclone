import Foundation

/// Mock implementation of MapStyleProviding for unit tests.
///
/// This mock allows testing code that depends on MapStyleProviding without requiring
/// the real manager. It provides configurable behavior for all protocol methods.
final class MockMapStyleProvider: MapStyleProviding {
    private(set) var currentStyle: MapStyle = .standard
    var availableStyles: [MapStyle] = MapStyle.allCases
    var setStyleCallCount = 0
    var lastSetStyle: MapStyle?

    /// The URL to return from URL methods. Defaults to a temporary file URL.
    var stubbedStyleURL: URL = FileManager.default.temporaryDirectory
        .appendingPathComponent("mock-style.json")

    /// Error to throw from URL methods. If nil, returns stubbedStyleURL.
    var errorToThrow: Error?

    /// Sets the current style and tracks the call for verification.
    func setStyle(_ style: MapStyle) {
        currentStyle = style
        lastSetStyle = style
        setStyleCallCount += 1
    }

    /// Returns the stubbed URL or throws the configured error.
    func downloadStyleURL(for _: MapStyle) throws -> URL {
        if let error = errorToThrow {
            throw error
        }
        return stubbedStyleURL
    }

    /// Returns the stubbed URL or throws the configured error.
    func renderStyleURL(for _: MapStyle) throws -> URL {
        if let error = errorToThrow {
            throw error
        }
        return stubbedStyleURL
    }

    /// Returns the stubbed URL or throws the configured error.
    func downloadStyleURLAsync(for _: MapStyle) async throws -> URL {
        if let error = errorToThrow {
            throw error
        }
        return stubbedStyleURL
    }

    /// Returns the stubbed URL or throws the configured error.
    func renderStyleURLAsync(for _: MapStyle) async throws -> URL {
        if let error = errorToThrow {
            throw error
        }
        return stubbedStyleURL
    }
}
