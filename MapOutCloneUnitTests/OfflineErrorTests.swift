import Testing

@Suite("OfflineError Tests")
struct OfflineErrorTests {
    /// Verifies packCreationFailed has a descriptive error message.
    @Test("packCreationFailed has descriptive error message")
    func packCreationFailedHasDescription() {
        let error = OfflineError.packCreationFailed
        #expect(error.errorDescription == "Failed to create offline pack")
    }

    /// Verifies invalidStyle has a descriptive error message.
    @Test("invalidStyle has descriptive error message")
    func invalidStyleHasDescription() {
        let error = OfflineError.invalidStyle
        #expect(error.errorDescription == "Invalid map style for offline download")
    }

    /// Verifies downloadFailed includes the server message.
    @Test("downloadFailed includes message")
    func downloadFailedIncludesMessage() {
        let error = OfflineError.downloadFailed("Network down")
        #expect(error.errorDescription == "Download failed: Network down")
    }

    /// Verifies downloadModeDisabled has a descriptive error message.
    @Test("downloadModeDisabled has descriptive error message")
    func downloadModeDisabledHasDescription() {
        let error = OfflineError.downloadModeDisabled
        #expect(error.errorDescription == "Downloads are only allowed when in download mode")
    }

    /// Verifies errors with associated values are equatable.
    @Test("downloadFailed errors compare with message")
    func downloadFailedErrorsAreEquatable() {
        #expect(OfflineError.downloadFailed("A") == OfflineError.downloadFailed("A"))
        #expect(OfflineError.downloadFailed("A") != OfflineError.downloadFailed("B"))
    }
}
