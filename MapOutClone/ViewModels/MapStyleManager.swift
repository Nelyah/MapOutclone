import Foundation
import OSLog

/// Manages the current map style selection and layer configuration.
///
/// Provides observable state for SwiftUI and resolves style URLs for
/// both downloads (all sources) and rendering (configurable layers).
///
/// MainActor-isolated because it holds @Observable UI state (isReady, currentStyle)
/// that SwiftUI views read. Without isolation, these could be mutated from
/// arbitrary threads in async contexts, causing race conditions.
@MainActor
@Observable
final class MapStyleManager: MapStyleProviding {
    // MARK: - Ready State

    /// Indicates whether the manager has completed initial style preparation.
    ///
    /// For vector styles, this means the base style has been fetched.
    /// For raster styles, this is immediately true after `prepareInitialStyle()`.
    /// Views should observe this to show loading state until ready.
    private(set) var isReady = false

    /// Last preparation error message, if initial style setup failed.
    ///
    /// This enables UI/diagnostics to distinguish "ready but degraded"
    /// from fully successful startup.
    private(set) var stylePreparationError: String?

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
    /// cause render style URLs to be regenerated. Configuration is
    /// automatically persisted to UserDefaults on change.
    var layerConfiguration: MapLayerConfiguration = .init() {
        didSet {
            if !isLoadingConfiguration {
                saveConfiguration()
            }
        }
    }

    // MARK: - Dependencies

    private let styleFileManager: StyleFileManaging
    private let contourProvider: ContourTileProviding
    private let styleDataFetcher: StyleDataFetching
    private let userDefaults: UserDefaults

    /// Guard flag to prevent saveConfiguration during loadConfiguration.
    private var isLoadingConfiguration = false

    /// Cache for fetched vector style base data, keyed by style URL.
    private var vectorStyleCache: [URL: Data] = [:]

    private static let configurationKey = "MapLayerConfiguration"

    // MARK: - Initialization

    /// Creates a style manager with default dependencies.
    init() {
        styleFileManager = DefaultStyleFileManager()
        contourProvider = ThunderforestContourProvider()
        styleDataFetcher = URLSessionStyleDataFetcher()
        userDefaults = .standard
        loadConfiguration()
    }

    /// Creates a style manager with injected dependencies for testing.
    init(
        styleFileManager: StyleFileManaging,
        contourProvider: ContourTileProviding,
        styleDataFetcher: StyleDataFetching? = nil,
        userDefaults: UserDefaults = .standard
    ) {
        self.styleFileManager = styleFileManager
        self.contourProvider = contourProvider
        self.styleDataFetcher = styleDataFetcher ?? URLSessionStyleDataFetcher()
        self.userDefaults = userDefaults
        loadConfiguration()
    }

    // MARK: - Style URLs (Sync - for raster styles or cached vector styles)

    /// Returns the download style URL for the given style.
    ///
    /// Download styles include ALL sources and layers regardless of
    /// layer configuration. Use this for OfflineManager downloads.
    ///
    /// For raster styles, this works synchronously.
    /// For vector styles, use `downloadStyleURLAsync(for:)` first time to fetch the base style.
    func downloadStyleURL(for style: MapStyle) throws -> URL {
        try styleFileManager.downloadStyleURL(for: style) {
            try generateDownloadStyleData(for: style)
        }
    }

    /// Returns the render style URL for the given style.
    ///
    /// Render styles respect the current layer configuration.
    /// Use this for MapView display.
    ///
    /// For raster styles, this works synchronously.
    /// For vector styles, use `renderStyleURLAsync(for:)` first time to fetch the base style.
    func renderStyleURL(for style: MapStyle) throws -> URL {
        try styleFileManager.renderStyleURL(for: style, configuration: layerConfiguration) {
            try generateRenderStyleData(for: style)
        }
    }

    /// Convenience: render style URL for current style.
    var currentRenderStyleURL: URL? {
        try? renderStyleURL(for: currentStyle)
    }

    // MARK: - Initial Style Preparation

    /// Prepares the initial style for rendering.
    ///
    /// For vector styles, this fetches the base style data asynchronously.
    /// For raster styles, this is a no-op as they work synchronously.
    /// Sets `isReady` to true when complete, regardless of success or failure.
    ///
    /// Call this in a `.task` modifier before showing the map.
    func prepareInitialStyle() async {
        stylePreparationError = nil

        if !currentStyle.usesRasterTiles {
            // Vector style: need to fetch base style
            do {
                try await ensureVectorStyleCached(for: currentStyle)
            } catch {
                // Log error but still mark as ready (style won't render properly)
                AppLogger.style.error("Failed to fetch vector style: \(error.localizedDescription)")
                stylePreparationError = error.localizedDescription
            }
        }
        isReady = true
    }

    // MARK: - Style URLs (Async - fetches vector styles if needed)

    /// Returns the download style URL, fetching vector style base if needed.
    ///
    /// Use this for vector styles that need to fetch from a remote URL.
    func downloadStyleURLAsync(for style: MapStyle) async throws -> URL {
        if !style.usesRasterTiles {
            try await ensureVectorStyleCached(for: style)
        }
        return try downloadStyleURL(for: style)
    }

    /// Returns the render style URL, fetching vector style base if needed.
    ///
    /// Use this for vector styles that need to fetch from a remote URL.
    func renderStyleURLAsync(for style: MapStyle) async throws -> URL {
        if !style.usesRasterTiles {
            try await ensureVectorStyleCached(for: style)
        }
        return try renderStyleURL(for: style)
    }

    // MARK: - Private

    /// Ensures the base vector style is cached for the given style.
    private func ensureVectorStyleCached(for style: MapStyle) async throws {
        guard let styleURL = style.styleURL else {
            throw StyleResolutionError.missingStyleURL(style: style)
        }

        if vectorStyleCache[styleURL] == nil {
            let data = try await styleDataFetcher.fetchStyleData(from: styleURL)
            vectorStyleCache[styleURL] = data
        }
    }

    /// Style generation mode used to resolve render vs download semantics.
    private enum StyleBuildMode {
        case download
        case render(configuration: MapLayerConfiguration)

        /// Whether all layers/sources should be forced on for offline download.
        var includeAllForDownload: Bool {
            switch self {
            case .download:
                true
            case .render:
                false
            }
        }

        /// Effective configuration for the style generation mode.
        var configuration: MapLayerConfiguration {
            switch self {
            case .download:
                MapLayerConfiguration()
            case let .render(configuration):
                configuration
            }
        }
    }

    /// Generates style JSON data for a style and build mode.
    ///
    /// - Parameters:
    ///   - style: Style being generated.
    ///   - mode: Download or render generation mode.
    /// - Returns: Generated style JSON data.
    /// - Throws: `StyleResolutionError` when required source/style data is missing.
    private func generateStyleData(for style: MapStyle, mode: StyleBuildMode) throws -> Data {
        if style.usesRasterTiles {
            return try generateRasterStyleData(for: style, mode: mode)
        }
        return try generateVectorStyleData(for: style, mode: mode)
    }

    /// Generates style JSON data for raster styles.
    ///
    /// - Parameters:
    ///   - style: Raster style being generated.
    ///   - mode: Download or render generation mode.
    /// - Returns: Raster style JSON data.
    /// - Throws: `StyleResolutionError.missingTileURL` when tile URL is absent.
    private func generateRasterStyleData(for style: MapStyle, mode: StyleBuildMode) throws -> Data {
        guard let tileURL = style.tileURL else {
            throw StyleResolutionError.missingTileURL(style: style)
        }

        switch mode {
        case .download:
            return try StyleJSONBuilder.buildDownloadStyle(
                for: style,
                tileURL: tileURL,
                contourProvider: contourProvider
            )
        case let .render(configuration):
            return try StyleJSONBuilder.buildRenderStyle(
                for: style,
                tileURL: tileURL,
                configuration: configuration,
                contourProvider: contourProvider
            )
        }
    }

    /// Generates style JSON data for vector styles.
    ///
    /// - Parameters:
    ///   - style: Vector style being generated.
    ///   - mode: Download or render generation mode.
    /// - Returns: Vector style JSON data merged with overlays.
    /// - Throws: `StyleResolutionError` when style URL/cache is unavailable.
    private func generateVectorStyleData(for style: MapStyle, mode: StyleBuildMode) throws -> Data {
        guard let styleURL = style.styleURL else {
            throw StyleResolutionError.missingStyleURL(style: style)
        }
        guard let baseStyleData = vectorStyleCache[styleURL] else {
            let modeDescription: String
            switch mode {
            case .download:
                modeDescription = "downloadStyleURLAsync"
            case .render:
                modeDescription = "renderStyleURLAsync"
            }
            throw StyleResolutionError.styleGenerationFailed(
                reason: "Vector style not cached. Call \(modeDescription) first."
            )
        }

        return try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseStyleData,
            contourProvider: contourProvider,
            configuration: mode.configuration,
            includeAllForDownload: mode.includeAllForDownload
        )
    }

    private func generateDownloadStyleData(for style: MapStyle) throws -> Data {
        try generateStyleData(for: style, mode: .download)
    }

    private func generateRenderStyleData(for style: MapStyle) throws -> Data {
        try generateStyleData(
            for: style,
            mode: .render(configuration: layerConfiguration)
        )
    }

    // MARK: - Configuration Persistence

    /// Loads saved configuration from UserDefaults.
    ///
    /// Uses `isLoadingConfiguration` guard to prevent the `didSet` observer
    /// from triggering `saveConfiguration()` during load.
    private func loadConfiguration() {
        isLoadingConfiguration = true
        defer { isLoadingConfiguration = false }

        guard let data = userDefaults.data(forKey: Self.configurationKey),
              let config = try? JSONDecoder().decode(MapLayerConfiguration.self, from: data)
        else {
            return
        }
        layerConfiguration = config
    }

    /// Saves current configuration to UserDefaults.
    private func saveConfiguration() {
        guard let data = try? JSONEncoder().encode(layerConfiguration) else {
            return
        }
        userDefaults.set(data, forKey: Self.configurationKey)
    }
}
