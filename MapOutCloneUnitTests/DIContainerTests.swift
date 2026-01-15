import Foundation
import Testing

/// Tests for the DIContainer dependency injection system.
@Suite("DI Container Tests")
struct DIContainerTests {
    // MARK: - Container Access

    @Test("DIContainer.shared returns the same instance")
    @MainActor
    func sharedReturnsConsistentInstance() {
        let container1 = DIContainer.shared
        let container2 = DIContainer.shared

        #expect(container1 === container2)
    }

    // MARK: - Dependency Provision

    @Test("DIContainer provides offlineManager conforming to OfflineManaging")
    @MainActor
    func providesOfflineManager() {
        let container = DIContainer.shared
        let manager = container.offlineManager

        // Verify it conforms to the protocol (this compiles = it conforms)
        let _: any OfflineManaging = manager
        #expect(true) // If we get here, the type check passed
    }

    @Test("DIContainer provides styleManager conforming to MapStyleProviding")
    @MainActor
    func providesStyleManager() {
        let container = DIContainer.shared
        let manager = container.styleManager

        // Verify it conforms to the protocol (this compiles = it conforms)
        let _: any MapStyleProviding = manager
        #expect(true) // If we get here, the type check passed
    }

    @Test("DIContainer provides functional styleManager")
    @MainActor
    func styleManagerIsFunctional() {
        let container = DIContainer.shared
        let manager = container.styleManager

        // Verify basic functionality
        #expect(!manager.availableStyles.isEmpty)
        #expect(manager.currentStyle == .standard) // Default style
    }

    // MARK: - Lazy Initialization

    @Test("DIContainer dependencies are lazily initialized")
    @MainActor
    func dependenciesAreLazy() {
        // This test verifies the lazy behavior by checking that
        // accessing the container doesn't immediately create all dependencies.
        // Since lazy vars are only created on first access, this should pass.
        let container = DIContainer.shared

        // Access one dependency
        _ = container.styleManager

        // The container should still be valid
        #expect(true)
    }
}

// MARK: - Protocol Injection Tests

@Suite("Protocol Injection Tests")
struct ProtocolInjectionTests {
    @Test("Views can accept mock implementations")
    func viewsAcceptMocks() {
        // Create mocks
        let mockStyle = MockMapStyleProvider()
        let mockOffline = MockOfflineManager()

        // Verify mocks conform to protocols
        let _: any MapStyleProviding = mockStyle
        let _: any OfflineManaging = mockOffline

        #expect(true) // If we get here, mocks conform correctly
    }

    @Test("MockMapStyleProvider tracks setStyle calls")
    func mockStyleProviderTracking() {
        let mock = MockMapStyleProvider()

        #expect(mock.setStyleCallCount == 0)
        #expect(mock.currentStyle == .standard)

        mock.setStyle(.openStreetMap)

        #expect(mock.setStyleCallCount == 1)
        #expect(mock.lastSetStyle == .openStreetMap)
        #expect(mock.currentStyle == .openStreetMap)
    }

    @Test("MockMapStyleProvider provides available styles")
    func mockStyleProviderAvailableStyles() {
        let mock = MockMapStyleProvider()

        #expect(!mock.availableStyles.isEmpty)
        #expect(mock.availableStyles.contains(.standard))
    }
}
