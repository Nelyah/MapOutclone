import Foundation
import Testing

// MARK: - Mock Conformance Tests

/// Tests for mock implementations of Domain protocols.
///
/// These tests verify that mocks correctly implement protocol contracts,
/// enabling unit testing of components that depend on these protocols.
/// Views use concrete types for @Observable tracking, but internal
/// dependencies (repositories, services) still use protocol injection.
@Suite("Mock Conformance Tests")
struct MockConformanceTests {
    @Test("Mocks conform to Domain protocols")
    func mocksConformToProtocols() {
        // Create mocks
        let mockStyle = MockMapStyleProvider()
        let mockOffline = MockOfflineManager()

        // Verify mocks conform to protocols
        let _: any MapStyleProviding = mockStyle
        let _: any OfflineManaging = mockOffline

        // Compilation of this test verifies the mocks conform to protocols correctly
        #expect(true) // Compilation success is the assertion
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
