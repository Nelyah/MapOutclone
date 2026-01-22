import Foundation

/// Protocol for map style management, enabling dependency injection and testability.
///
/// This protocol defines the core interface for managing map styles, including
/// style selection and URL generation for both downloading and rendering.
protocol MapStyleProviding {
    /// The currently selected map style.
    var currentStyle: MapStyle { get }

    /// All available map styles that can be selected.
    var availableStyles: [MapStyle] { get }

    /// Sets the current map style.
    ///
    /// - Parameter style: The new style to use.
    func setStyle(_ style: MapStyle)

    /// Returns the style URL for downloading offline regions.
    ///
    /// Download styles include ALL sources and layers regardless of
    /// layer configuration. Use this for OfflineManager downloads.
    ///
    /// - Parameter style: The style to get the download URL for.
    /// - Returns: A file URL to the style JSON.
    /// - Throws: `StyleResolutionError` if the style URL cannot be generated.
    func downloadStyleURL(for style: MapStyle) throws -> URL

    /// Returns the style URL for rendering the map.
    ///
    /// Render styles respect the current layer configuration.
    /// Use this for MapView display.
    ///
    /// - Parameter style: The style to get the render URL for.
    /// - Returns: A file URL to the style JSON.
    /// - Throws: `StyleResolutionError` if the style URL cannot be generated.
    func renderStyleURL(for style: MapStyle) throws -> URL

    /// Asynchronously returns the style URL for downloading, fetching remote styles if needed.
    ///
    /// Use this for vector styles that may need to fetch from a remote URL first.
    ///
    /// - Parameter style: The style to get the download URL for.
    /// - Returns: A file URL to the style JSON.
    /// - Throws: `StyleResolutionError` if the style URL cannot be generated.
    func downloadStyleURLAsync(for style: MapStyle) async throws -> URL

    /// Asynchronously returns the style URL for rendering, fetching remote styles if needed.
    ///
    /// Use this for vector styles that may need to fetch from a remote URL first.
    ///
    /// - Parameter style: The style to get the render URL for.
    /// - Returns: A file URL to the style JSON.
    /// - Throws: `StyleResolutionError` if the style URL cannot be generated.
    func renderStyleURLAsync(for style: MapStyle) async throws -> URL
}
