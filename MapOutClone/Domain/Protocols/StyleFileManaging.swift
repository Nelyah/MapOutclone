import Foundation

/// Manages style JSON file lifecycle with stable cache keys.
protocol StyleFileManaging {
    /// Returns the URL for a download style, generating if needed.
    ///
    /// Download styles include all sources and don't vary by configuration.
    func downloadStyleURL(for style: MapStyle, generator: () throws -> Data) throws -> URL

    /// Returns the URL for a render style, generating if needed.
    ///
    /// Render styles vary by configuration (layer visibility).
    func renderStyleURL(
        for style: MapStyle,
        configuration: MapLayerConfiguration,
        generator: () throws -> Data
    ) throws -> URL

    /// Invalidates the cached render style for a given configuration.
    func invalidateRenderStyle(for style: MapStyle, configuration: MapLayerConfiguration) throws

    /// Clears all cached style files.
    func clearAll() throws
}
