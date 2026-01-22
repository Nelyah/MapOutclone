import Foundation
import Testing

@testable import MapOutClone

@Suite("MapStyleManager Tests")
struct MapStyleManagerTests {
    // MARK: - Initialization Tests

    @Test("Default style is standard")
    func defaultStyleIsStandard() {
        let manager = MapStyleManager()
        #expect(manager.currentStyle == .standard)
    }

    @Test("Manager initializes with non-empty available styles")
    func managerInitializesWithNonEmptyAvailableStyles() {
        let manager = MapStyleManager()
        #expect(!manager.availableStyles.isEmpty)
    }

    // MARK: - Style Switching Tests

    @Test("Can switch to standard style")
    func canSwitchToStandardStyle() {
        let manager = MapStyleManager()
        manager.setStyle(.standard)
        #expect(manager.currentStyle == .standard)
    }

    @Test("Can switch back to terrain style")
    func canSwitchBackToTerrainStyle() {
        let manager = MapStyleManager()
        manager.setStyle(.standard)
        manager.setStyle(.terrain)
        #expect(manager.currentStyle == .terrain)
    }

    @Test("Setting same style is idempotent")
    func settingSameStyleIsIdempotent() {
        let manager = MapStyleManager()
        let initialStyle = manager.currentStyle
        manager.setStyle(initialStyle)
        #expect(manager.currentStyle == initialStyle)
    }

    @Test("Can cycle through all styles")
    func canCycleThroughAllStyles() {
        let manager = MapStyleManager()
        for style in MapStyle.allCases {
            manager.setStyle(style)
            #expect(manager.currentStyle == style)
        }
    }

    // MARK: - Available Styles Tests

    @Test("Available styles includes all cases")
    func availableStylesIncludesAllCases() {
        let manager = MapStyleManager()
        #expect(manager.availableStyles == MapStyle.allCases)
    }

    @Test("Available styles contains terrain")
    func availableStylesContainsTerrain() {
        let manager = MapStyleManager()
        #expect(manager.availableStyles.contains(.terrain))
    }

    @Test("Available styles contains standard")
    func availableStylesContainsStandard() {
        let manager = MapStyleManager()
        #expect(manager.availableStyles.contains(.standard))
    }

    @Test("Available styles count matches all cases")
    func availableStylesCountMatchesAllCases() {
        let manager = MapStyleManager()
        #expect(manager.availableStyles.count == MapStyle.allCases.count)
    }

    // MARK: - Protocol Conformance Tests

    @Test("Manager conforms to MapStyleProviding")
    func managerConformsToMapStyleProviding() {
        let manager = MapStyleManager()
        let _: any MapStyleProviding = manager
    }

    @Test("Protocol methods work through protocol type")
    func protocolMethodsWorkThroughProtocolType() {
        let manager: any MapStyleProviding = MapStyleManager()
        #expect(manager.currentStyle == .standard)
        #expect(!manager.availableStyles.isEmpty)
    }

    // MARK: - Multiple Instance Tests

    @Test("Multiple managers are independent")
    func multipleManagersAreIndependent() {
        let manager1 = MapStyleManager()
        let manager2 = MapStyleManager()

        manager1.setStyle(.terrain)

        #expect(manager1.currentStyle == .terrain)
        #expect(manager2.currentStyle == .standard)
    }

    // MARK: - State Consistency Tests

    @Test("Current style is always in available styles")
    func currentStyleIsAlwaysInAvailableStyles() {
        let manager = MapStyleManager()
        for style in MapStyle.allCases {
            manager.setStyle(style)
            #expect(manager.availableStyles.contains(manager.currentStyle))
        }
    }
}
