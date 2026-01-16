import Testing

@Suite("StyleResolutionError Tests")
struct StyleResolutionErrorTests {
    /// Ensures missing style URL errors include the style display name.
    @Test("Missing style URL includes display name")
    func missingStyleURLIncludesDisplayName() {
        let error = StyleResolutionError.missingStyleURL(style: .standard)
        #expect(error.errorDescription?.contains(MapStyle.standard.displayName) == true)
    }

    /// Ensures missing tile URL errors include the style display name.
    @Test("Missing tile URL includes display name")
    func missingTileURLIncludesDisplayName() {
        let error = StyleResolutionError.missingTileURL(style: .terrain)
        #expect(error.errorDescription?.contains(MapStyle.terrain.displayName) == true)
    }
}
