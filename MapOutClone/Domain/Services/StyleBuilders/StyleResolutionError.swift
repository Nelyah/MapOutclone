import Foundation

/// Errors that can occur during style URL resolution.
enum StyleResolutionError: LocalizedError {
    case missingStyleURL(style: MapStyle)
    case missingTileURL(style: MapStyle)
    case styleGenerationFailed(reason: String)

    /// Provides a user-facing description of the error.
    var errorDescription: String? {
        switch self {
        case let .missingStyleURL(style):
            "Style URL is not configured for \(style.displayName)"
        case let .missingTileURL(style):
            "Tile URL is not configured for raster style \(style.displayName)"
        case let .styleGenerationFailed(reason):
            "Failed to generate style: \(reason)"
        }
    }
}
