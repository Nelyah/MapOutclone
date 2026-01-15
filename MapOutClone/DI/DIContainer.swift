import Foundation

/// Composition root providing singleton access to application dependencies.
///
/// All dependencies are lazily initialized on first access. This ensures:
/// - Faster app startup (no eager initialization)
/// - Dependencies only created when needed
/// - Single source of truth for dependency creation
///
/// For unit testing, inject mock dependencies directly into views rather than
/// using this container. Views accept protocol types, enabling easy testing.
///
/// Usage in app:
/// ```swift
/// let container = DIContainer.shared
/// ContentView(
///     styleManager: container.styleManager,
///     offlineManager: container.offlineManager
/// )
/// ```
///
/// Usage in tests:
/// ```swift
/// ContentView(
///     styleManager: MockMapStyleProvider(),
///     offlineManager: MockOfflineManager()
/// )
/// ```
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

    /// Manager for offline map region downloads and persistence.
    lazy var offlineManager: any OfflineManaging = OfflineManager(
        regionRepository: offlineRegionRepository
    )

    /// Manager for map style/layer selection.
    lazy var styleManager: any MapStyleProviding = MapStyleManager()

    private init() {}
}
