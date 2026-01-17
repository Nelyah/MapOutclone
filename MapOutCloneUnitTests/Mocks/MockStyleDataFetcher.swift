import Foundation

/// Mock style data fetcher for testing.
final class MockStyleDataFetcher: StyleDataFetching {
    /// Mapping of URLs to their mock response data.
    var mockResponses: [URL: Data] = [:]

    /// Error to throw on fetch, if set.
    var errorToThrow: Error?

    /// URLs that were fetched.
    var fetchedURLs: [URL] = []

    func fetchStyleData(from url: URL) async throws -> Data {
        fetchedURLs.append(url)

        if let error = errorToThrow {
            throw error
        }

        if let data = mockResponses[url] {
            return data
        }

        throw StyleResolutionError.styleGenerationFailed(
            reason: "No mock response for \(url)"
        )
    }

    /// Convenience to add a mock JSON response.
    func addMockStyleJSON(_ json: [String: Any], for url: URL) throws {
        mockResponses[url] = try JSONSerialization.data(withJSONObject: json)
    }
}
