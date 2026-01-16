import Foundation

/// Provides resolved style URLs without exposing style construction details.
protocol StyleProviding {
    /// Returns the current style URL for display or download.
    func currentStyleURL() throws -> URL
}
