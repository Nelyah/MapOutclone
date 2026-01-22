import Foundation
import Testing

@Suite("MapStyleManager Persistence Tests")
struct MapStyleManagerPersistenceTests {
    /// Clears the standard UserDefaults to ensure test isolation.
    @MainActor
    private func clearStandardDefaults() {
        UserDefaults.standard.removeObject(forKey: "MapLayerConfiguration")
    }

    @Test("Saves configuration to UserDefaults on change")
    @MainActor
    func savesConfigurationOnChange() {
        // Clear any previously persisted config from other tests
        clearStandardDefaults()

        // Given: Fresh UserDefaults
        let defaults = UserDefaults(suiteName: "test-persistence")!
        defaults.removePersistentDomain(forName: "test-persistence")

        let manager = MapStyleManager(
            styleFileManager: MockStyleFileManager(),
            contourProvider: MockContourProvider(),
            userDefaults: defaults
        )

        // When: Configuration changes
        manager.layerConfiguration.contoursEnabled = false
        manager.layerConfiguration.hikingTrailsEnabled = true

        // Then: UserDefaults should have the data
        let data = defaults.data(forKey: "MapLayerConfiguration")
        #expect(data != nil)

        let decoded = try? JSONDecoder().decode(MapLayerConfiguration.self, from: data!)
        #expect(decoded?.contoursEnabled == false)
        #expect(decoded?.hikingTrailsEnabled == true)
    }

    @Test("Loads configuration from UserDefaults on init")
    @MainActor
    func loadsConfigurationOnInit() {
        // Given: Saved configuration in UserDefaults
        let defaults = UserDefaults(suiteName: "test-persistence-load")!
        defaults.removePersistentDomain(forName: "test-persistence-load")

        var savedConfig = MapLayerConfiguration()
        savedConfig.contoursEnabled = false
        savedConfig.cyclingTrailsEnabled = true
        guard let data = try? JSONEncoder().encode(savedConfig) else {
            Issue.record("Failed to encode test configuration")
            return
        }
        defaults.set(data, forKey: "MapLayerConfiguration")

        // When: Creating manager
        let manager = MapStyleManager(
            styleFileManager: MockStyleFileManager(),
            contourProvider: MockContourProvider(),
            userDefaults: defaults
        )

        // Then: Configuration should be loaded
        #expect(manager.layerConfiguration.contoursEnabled == false)
        #expect(manager.layerConfiguration.cyclingTrailsEnabled == true)
    }
}
