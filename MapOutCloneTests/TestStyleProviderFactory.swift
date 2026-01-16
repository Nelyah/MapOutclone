import Foundation

@testable import MapOutClone

/// Provides a deterministic style provider for tests.
enum TestStyleProviderFactory {
    /// Returns a factory that always resolves to the same local file URL.
    static func make() -> (MapStyle) -> StyleProviding {
        { _ in
            TestStyleProvider(url: URL(fileURLWithPath: "/tmp/test-style.json"))
        }
    }
}

/// Test-only style provider that returns a fixed URL.
private struct TestStyleProvider: StyleProviding {
    let url: URL

    /// Returns the fixed style URL for tests.
    func currentStyleURL() throws -> URL {
        url
    }
}
