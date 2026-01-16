import Testing

@Suite("OfflineStyleStatusProvider Tests", .serialized)
struct OfflineStyleStatusProviderTests {
    /// Ensures the provider mirrors the loader's status.
    @Test("Provider mirrors loader status")
    func providerMirrorsLoaderStatus() {
        let provider = OfflineStyleStatusProvider(
            contourProvider: nil,
            includeContours: false
        )

        let expected = OfflineStyleLoader.offlineStyleStatus()
        let actual = provider.offlineStyleStatus()

        #expect(actual == expected)
    }
}
