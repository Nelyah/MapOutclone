import Foundation

/// Abstracts bundle resource access for testability.
protocol BundleProviding {
    /// Returns the URL for a resource in the bundle.
    func url(forResource name: String?, withExtension ext: String?) -> URL?
}

extension Bundle: BundleProviding {}
