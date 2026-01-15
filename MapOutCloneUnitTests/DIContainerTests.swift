import Foundation
import Testing

// Note: DIContainer tests are in the integration test target since DIContainer
// creates concrete types (OfflineManager, MapStyleManager) that require MapLibre.

// MARK: - Protocol Injection Tests

/// Tests for protocol-based dependency injection.
/// These tests verify that mock implementations can be used for testing.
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

        mock.setStyle(.terrain)

        #expect(mock.setStyleCallCount == 1)
        #expect(mock.lastSetStyle == .terrain)
        #expect(mock.currentStyle == .terrain)
    }

    @Test("MockMapStyleProvider provides available styles")
    func mockStyleProviderAvailableStyles() {
        let mock = MockMapStyleProvider()

        #expect(!mock.availableStyles.isEmpty)
        #expect(mock.availableStyles.contains(.standard))
    }

    @Test("MockOfflineManager can simulate region downloads")
    func mockOfflineManagerBasics() {
        let mock = MockOfflineManager()

        #expect(mock.regions.isEmpty)
        #expect(mock.activeDownloadCount == 0)
        #expect(mock.isDownloadModeEnabled == false)

        // Can change mode
        mock.isDownloadModeEnabled = true
        #expect(mock.isDownloadModeEnabled == true)
    }
}
