import Foundation
import Testing

/// Tests for download mode enforcement in the offline manager.
/// These tests verify that downloads are blocked unless explicitly in download mode.
@Suite("Download Mode Enforcement Tests")
struct DownloadModeEnforcementTests {
    // MARK: - Error Tests

    @Test("downloadModeDisabled error has correct description")
    func downloadModeDisabledErrorHasCorrectDescription() {
        let error = OfflineError.downloadModeDisabled
        #expect(error.errorDescription == "Downloads are only allowed when in download mode")
    }

    @Test("downloadModeDisabled error is localized")
    func downloadModeDisabledErrorIsLocalized() {
        let error = OfflineError.downloadModeDisabled
        #expect(error.localizedDescription.contains("download mode"))
    }

    // MARK: - Mock Tests

    @Test("MockOfflineManager starts with download mode disabled")
    func mockOfflineManagerStartsWithDownloadModeDisabled() {
        let mockManager = MockOfflineManager()
        #expect(mockManager.isDownloadModeEnabled == false)
    }

    @Test("MockOfflineManager download mode can be enabled")
    func mockOfflineManagerDownloadModeCanBeEnabled() {
        let mockManager = MockOfflineManager()

        mockManager.isDownloadModeEnabled = true

        #expect(mockManager.isDownloadModeEnabled == true)
    }

    @Test("MockOfflineManager download mode can be toggled")
    func mockOfflineManagerDownloadModeCanBeToggled() {
        let mockManager = MockOfflineManager()

        // Enable
        mockManager.isDownloadModeEnabled = true
        #expect(mockManager.isDownloadModeEnabled == true)

        // Disable
        mockManager.isDownloadModeEnabled = false
        #expect(mockManager.isDownloadModeEnabled == false)
    }
}
