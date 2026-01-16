import Foundation

/// Context for style resolution - affects caching and offline behavior.
enum StyleResolutionContext {
    /// For map display - prefers offline-first approach for standard style.
    case display
    /// For offline downloads - uses online URLs for tile fetching.
    case download
}

/// Single source of truth for resolving map style URLs.
///
/// This service centralizes style URL resolution logic that was previously
/// scattered across MapView, GridSelectionMapView, and OfflineManager.
/// It ensures consistent behavior for both display and download contexts.
enum MapStyleResolver {
    /// Resolves the appropriate URL for a given map style and context.
    ///
    /// - Parameters:
    ///   - style: The map style to resolve
    ///   - context: Whether this is for display or download
    /// - Returns: The resolved style URL
    /// - Throws: StyleResolutionError if the URL cannot be resolved
    static func resolveStyleURL(for style: MapStyle, context: StyleResolutionContext) throws -> URL {
        switch style {
        case .standard:
            try resolveStandardStyle(context: context)
        case .terrain:
            try resolveRasterStyle(style: style)
        }
    }

    // MARK: - Private

    private static func resolveStandardStyle(context: StyleResolutionContext) throws -> URL {
        switch context {
        case .display:
            // Offline-first: prefer bundled/cached tiles for display
            if let offlineURL = OfflineStyleLoader.offlineStyleURL() {
                return offlineURL
            }
            // Fallback to online if offline setup fails
            return try onlineStandardStyleURL()

        case .download:
            // For downloads, always use online URL to fetch tiles from server
            return try onlineStandardStyleURL()
        }
    }

    private static func onlineStandardStyleURL() throws -> URL {
        guard let url = MapStyle.standard.styleURL else {
            throw StyleResolutionError.missingStyleURL(style: .standard)
        }
        return url
    }

    private static func resolveRasterStyle(style: MapStyle) throws -> URL {
        guard let tileURL = style.tileURL else {
            throw StyleResolutionError.missingTileURL(style: style)
        }
        let contourProvider = MapTilerContourProvider()
        // Raster styles are dynamically generated JSON files.
        // The filename is deterministic based on style to allow caching.
        return try RasterStyleBuilder.createStyleURLThrowing(
            tileURLTemplate: tileURL,
            styleName: style.displayName,
            filename: "raster_\(style.rawValue)_style.json",
            contourProvider: contourProvider
        )
    }
}

/// Errors that can occur during style URL resolution.
enum StyleResolutionError: LocalizedError {
    case missingStyleURL(style: MapStyle)
    case missingTileURL(style: MapStyle)

    var errorDescription: String? {
        switch self {
        case let .missingStyleURL(style):
            "Style URL is not configured for \(style.displayName)"
        case let .missingTileURL(style):
            "Tile URL is not configured for raster style \(style.displayName)"
        }
    }
}
