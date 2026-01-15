import Foundation

/// Errors that can occur during offline map operations.
enum OfflineError: Error, LocalizedError, Equatable {
    /// Failed to create an offline pack.
    case packCreationFailed

    /// The map style is invalid for offline download.
    case invalidStyle

    /// The download failed with a specific message.
    case downloadFailed(String)

    /// Downloads are blocked because download mode is not enabled.
    case downloadModeDisabled

    var errorDescription: String? {
        switch self {
        case .packCreationFailed:
            "Failed to create offline pack"
        case .invalidStyle:
            "Invalid map style for offline download"
        case let .downloadFailed(message):
            "Download failed: \(message)"
        case .downloadModeDisabled:
            "Downloads are only allowed when in download mode"
        }
    }
}
