import Foundation

/// Manages the current map style selection and layer configuration.
///
/// Provides observable state for SwiftUI and resolves style URLs for
/// both downloads (all sources) and rendering (configurable layers).
@Observable
final class MapStyleManager: MapStyleProviding {
    // MARK: - Style Selection

    private(set) var currentStyle: MapStyle = .standard

    var availableStyles: [MapStyle] {
        MapStyle.allCases
    }

    func setStyle(_ style: MapStyle) {
        currentStyle = style
    }

    // MARK: - Layer Configuration

    /// User preferences for layer visibility.
    ///
    /// Changes to this configuration trigger SwiftUI updates and
    /// cause render style URLs to be regenerated.
    var layerConfiguration: MapLayerConfiguration = .init()

    // MARK: - Dependencies

    private let styleFileManager: StyleFileManaging
    private let contourProvider: ContourTileProviding

    // MARK: - Initialization

    /// Creates a style manager with default dependencies.
    init() {
        self.styleFileManager = DefaultStyleFileManager()
        self.contourProvider = MapTilerContourProvider()
    }

    /// Creates a style manager with injected dependencies for testing.
    init(styleFileManager: StyleFileManaging, contourProvider: ContourTileProviding) {
        self.styleFileManager = styleFileManager
        self.contourProvider = contourProvider
    }

    // MARK: - Style URLs

    /// Returns the download style URL for the given style.
    ///
    /// Download styles include ALL sources and layers regardless of
    /// layer configuration. Use this for OfflineManager downloads.
    func downloadStyleURL(for style: MapStyle) throws -> URL {
        try styleFileManager.downloadStyleURL(for: style) {
            try generateDownloadStyleData(for: style)
        }
    }

    /// Returns the render style URL for the given style.
    ///
    /// Render styles respect the current layer configuration.
    /// Use this for MapView display.
    func renderStyleURL(for style: MapStyle) throws -> URL {
        try styleFileManager.renderStyleURL(for: style, configuration: layerConfiguration) {
            try generateRenderStyleData(for: style)
        }
    }

    /// Convenience: render style URL for current style.
    var currentRenderStyleURL: URL? {
        try? renderStyleURL(for: currentStyle)
    }

    // MARK: - Private

    private func generateDownloadStyleData(for style: MapStyle) throws -> Data {
        guard let tileURL = style.tileURL else {
            throw StyleResolutionError.missingTileURL(style: style)
        }
        return try StyleJSONBuilder.buildDownloadStyle(
            for: style,
            tileURL: tileURL,
            contourProvider: contourProvider
        )
    }

    private func generateRenderStyleData(for style: MapStyle) throws -> Data {
        guard let tileURL = style.tileURL else {
            throw StyleResolutionError.missingTileURL(style: style)
        }
        return try StyleJSONBuilder.buildRenderStyle(
            for: style,
            tileURL: tileURL,
            configuration: layerConfiguration,
            contourProvider: contourProvider
        )
    }
}
