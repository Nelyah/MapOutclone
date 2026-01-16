import Foundation

/// Composition root providing singleton access to application dependencies.
///
/// All dependencies are lazily initialized on first access. This ensures:
/// - Faster app startup (no eager initialization)
/// - Dependencies only created when needed
/// - Single source of truth for dependency creation
///
/// ## Design Decision: Concrete Types for SwiftUI Observation
///
/// Views use concrete types (`MapStyleManager`, `OfflineManager`) rather than
/// protocol types (`any MapStyleProviding`, `any OfflineManaging`) to preserve
/// SwiftUI's `@Observable` tracking. Type erasure with `any` breaks observation.
///
/// Protocols are still used for internal dependencies (e.g., `OfflineRegionRepository`,
/// `NetworkBlockingPolicy`) where observation is not needed.
///
/// ## Usage
///
/// ```swift
/// let container = DIContainer.shared
/// ContentView(
///     styleManager: container.styleManager,
///     offlineManager: container.offlineManager
/// )
/// ```
///
/// For integration tests requiring the full dependency graph, use this container.
/// For unit tests of individual components, inject mocks at the repository/service level.
@MainActor
final class DIContainer {
    /// Shared container instance.
    static let shared = DIContainer()

    /// Repository for offline region persistence.
    /// Initialized first to allow migration before OfflineManager loads data.
    lazy var offlineRegionRepository: OfflineRegionRepository = {
        let repository = FileOfflineRegionRepository()
        // Migrate legacy data from UserDefaults on first access
        FileOfflineRegionRepository.migrateFromUserDefaults(to: repository)
        return repository
    }()

    /// Network blocking policy for offline map operations.
    /// Uses the shared OfflineNetworkBlocker singleton by default.
    lazy var networkBlockingPolicy: NetworkBlockingPolicy = OfflineNetworkBlocker.shared

    /// Manager for offline map region downloads and persistence.
    /// Returns concrete type to preserve @Observable tracking in SwiftUI views.
    lazy var offlineManager: OfflineManager = .init(
        regionRepository: offlineRegionRepository,
        networkPolicy: networkBlockingPolicy,
        styleProviderFactory: styleProviderFactory
    )

    /// Manager for map style/layer selection.
    /// Returns concrete type to preserve @Observable tracking in SwiftUI views.
    lazy var styleManager: MapStyleManager = .init()

    /// Factory for creating style providers per map style.
    var styleProviderFactory: (MapStyle) -> StyleProvider {
        { [unowned self] style in
            makeStyleProvider(for: style)
        }
    }

    private init() {}

    /// Builds a style provider for the given style selection.
    private func makeStyleProvider(for style: MapStyle) -> StyleProvider {
        let contourEnabled = true
        let contourProvider = contourEnabled ? MapTilerContourProvider() : nil
        let offlineStatusProvider = OfflineStyleStatusProvider(
            contourProvider: contourProvider,
            includeContours: contourEnabled
        )
        let onlineStyleURLProvider: () throws -> URL = {
            switch style {
            case .standard:
                guard let url = style.styleURL else {
                    throw StyleResolutionError.missingStyleURL(style: style)
                }
                return url
            case .terrain:
                guard let tileURL = style.tileURL else {
                    throw StyleResolutionError.missingTileURL(style: style)
                }
                return try RasterStyleBuilder.createStyleURLThrowing(
                    tileURLTemplate: tileURL,
                    styleName: style.displayName,
                    filename: "raster_\(style.rawValue)_style.json",
                    contourProvider: contourProvider
                )
            }
        }
        return StyleProvider(
            style: style,
            contourEnabled: contourEnabled,
            offlineStatusProvider: offlineStatusProvider,
            contourProvider: contourProvider,
            onlineStyleURLProvider: onlineStyleURLProvider
        )
    }
}
