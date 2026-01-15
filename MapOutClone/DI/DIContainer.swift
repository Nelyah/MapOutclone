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

    /// Network blocking policy for offline map operations.
    /// Uses the shared OfflineNetworkBlocker singleton by default.
    lazy var networkBlockingPolicy: NetworkBlockingPolicy = OfflineNetworkBlocker.shared

    /// Manager for offline map region downloads and persistence.
    /// Returns concrete type to preserve @Observable tracking in SwiftUI views.
    lazy var offlineManager: OfflineManager = OfflineManager(
        regionRepository: offlineRegionRepository,
        networkPolicy: networkBlockingPolicy
    )

    /// Manager for map style/layer selection.
    /// Returns concrete type to preserve @Observable tracking in SwiftUI views.
    lazy var styleManager: MapStyleManager = MapStyleManager()

    private init() {}
}
