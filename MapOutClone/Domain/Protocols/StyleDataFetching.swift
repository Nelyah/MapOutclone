import Foundation

/// Fetches style JSON data from remote URLs.
///
/// This protocol abstracts the network layer for fetching vector style JSON,
/// enabling dependency injection and testability.
protocol StyleDataFetching {
    /// Fetches style JSON data from the given URL.
    ///
    /// - Parameter url: The URL to fetch style data from.
    /// - Returns: The style JSON as Data.
    /// - Throws: Network or parsing errors.
    func fetchStyleData(from url: URL) async throws -> Data
}

/// Default implementation using URLSession.
final class URLSessionStyleDataFetcher: StyleDataFetching {
    private let session: URLSession

    /// Creates a fetcher with the specified URLSession.
    ///
    /// - Parameter session: The URLSession to use for requests.
    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchStyleData(from url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200 ... 299).contains(httpResponse.statusCode)
        else {
            throw StyleResolutionError.styleGenerationFailed(
                reason: "Failed to fetch style from \(url)"
            )
        }

        return data
    }
}
