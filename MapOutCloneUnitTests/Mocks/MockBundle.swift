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
