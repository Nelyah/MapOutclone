import Foundation

/// Describes the current availability and validity of the cached offline style file.
enum OfflineStyleStatus: Equatable {
    /// The offline style file exists and is valid.
    case available(URL)
    /// The offline style file is missing at the expected location.
    case missing(URL)
    /// The offline style file exists but is invalid.
    case invalid(URL, Error)

    /// Returns true when both statuses describe the same URL state.
    static func == (lhs: OfflineStyleStatus, rhs: OfflineStyleStatus) -> Bool {
        switch (lhs, rhs) {
        case let (.available(lhsURL), .available(rhsURL)):
            lhsURL == rhsURL
        case let (.missing(lhsURL), .missing(rhsURL)):
            lhsURL == rhsURL
        case let (.invalid(lhsURL, _), .invalid(rhsURL, _)):
            lhsURL == rhsURL
        default:
            false
        }
    }
}
