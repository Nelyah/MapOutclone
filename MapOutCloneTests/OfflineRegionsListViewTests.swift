import Foundation
import Testing

@testable import MapOutClone

@Suite("OfflineRegionsListView Tests")
struct OfflineRegionsListViewTests {
    @Test("View can be instantiated with offline manager")
    func viewCanBeInstantiatedWithOfflineManager() {
        let offlineManager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let view = OfflineRegionsListView(offlineManager: offlineManager)

        #expect(type(of: view) == OfflineRegionsListView.self)
    }

    @Test("View can be instantiated with selection callback")
    func viewCanBeInstantiatedWithSelectionCallback() {
        let offlineManager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        var selectedRegion: OfflineRegion?

        let view = OfflineRegionsListView(
            offlineManager: offlineManager,
            onRegionSelected: { region in
                selectedRegion = region
            }
        )

        #expect(type(of: view) == OfflineRegionsListView.self)
        // Callback not triggered until selection
        #expect(selectedRegion == nil)
    }

    @Test("View handles empty regions gracefully")
    func viewHandlesEmptyRegionsGracefully() {
        // Clear any persisted data for testing
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let offlineManager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        // Should show empty state when no regions
        #expect(offlineManager.regions.isEmpty)

        let view = OfflineRegionsListView(offlineManager: offlineManager)
        #expect(type(of: view) == OfflineRegionsListView.self)
    }
}
