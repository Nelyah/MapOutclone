import Foundation
import Testing

/// Tests for MapStyleResolver - centralizes style URL resolution logic.
@Suite("MapStyleResolver Tests")
struct MapStyleResolverTests {
    // MARK: - Standard Style Tests

    @Test("Standard style returns URL for display context")
    func standardStyleReturnsURLForDisplayContext() throws {
        // Standard style should always return a URL (either offline or online)
        let url = try MapStyleResolver.resolveStyleURL(for: .standard, context: .display)
        #expect(!url.absoluteString.isEmpty)
    }

    @Test("Standard style returns URL for download context")
    func standardStyleReturnsURLForDownloadContext() throws {
        // Download context should return online URL for fetching tiles
        let url = try MapStyleResolver.resolveStyleURL(for: .standard, context: .download)
        #expect(!url.absoluteString.isEmpty)
    }

    @Test("Standard style download URL is online")
    func standardStyleDownloadURLIsOnline() throws {
        // For downloads, we always want the online URL
        let url = try MapStyleResolver.resolveStyleURL(for: .standard, context: .download)
        #expect(url.scheme == "https" || url.scheme == "http")
    }

    // MARK: - Terrain Style Tests

    @Test("Terrain style returns URL")
    func terrainStyleReturnsURL() throws {
        let url = try MapStyleResolver.resolveStyleURL(for: .terrain, context: .display)
        #expect(!url.absoluteString.isEmpty)
    }

    @Test("Terrain style URL points to JSON file")
    func terrainStyleURLPointsToJSONFile() throws {
        let url = try MapStyleResolver.resolveStyleURL(for: .terrain, context: .display)
        #expect(url.pathExtension == "json")
    }

    @Test("Terrain style uses same URL for display and download")
    func terrainStyleUsesSameURLForDisplayAndDownload() throws {
        let displayURL = try MapStyleResolver.resolveStyleURL(for: .terrain, context: .display)
        let downloadURL = try MapStyleResolver.resolveStyleURL(for: .terrain, context: .download)
        #expect(displayURL == downloadURL)
    }

    // MARK: - Context Behavior Tests

    @Test("Display and download contexts may differ for standard style")
    func displayAndDownloadContextsMayDifferForStandardStyle() throws {
        // The display context may use offline URL while download uses online
        // We can't guarantee they're different (offline might not be available)
        // but we can verify both return valid URLs
        let displayURL = try MapStyleResolver.resolveStyleURL(for: .standard, context: .display)
        let downloadURL = try MapStyleResolver.resolveStyleURL(for: .standard, context: .download)

        #expect(!displayURL.absoluteString.isEmpty)
        #expect(!downloadURL.absoluteString.isEmpty)
    }
}

/// Tests for StyleResolutionError - error cases in style resolution.
@Suite("StyleResolutionError Tests")
struct StyleResolutionErrorTests {
    @Test("Missing style URL error has descriptive message")
    func missingStyleURLErrorHasDescriptiveMessage() {
        let error = StyleResolutionError.missingStyleURL(style: .standard)
        #expect(error.errorDescription?.contains("Standard") == true)
    }

    @Test("Missing tile URL error has descriptive message")
    func missingTileURLErrorHasDescriptiveMessage() {
        let error = StyleResolutionError.missingTileURL(style: .terrain)
        #expect(error.errorDescription?.contains("Terrain") == true)
    }

    @Test("Error descriptions are non-empty")
    func errorDescriptionsAreNonEmpty() {
        let styleError = StyleResolutionError.missingStyleURL(style: .standard)
        let tileError = StyleResolutionError.missingTileURL(style: .terrain)

        #expect(styleError.errorDescription?.isEmpty == false)
        #expect(tileError.errorDescription?.isEmpty == false)
    }
}

/// Tests for StyleResolutionContext enum.
@Suite("StyleResolutionContext Tests")
struct StyleResolutionContextTests {
    @Test("Display context exists")
    func displayContextExists() {
        let context: StyleResolutionContext = .display
        #expect(context == .display)
    }

    @Test("Download context exists")
    func downloadContextExists() {
        let context: StyleResolutionContext = .download
        #expect(context == .download)
    }

    @Test("Contexts are distinct")
    func contextsAreDistinct() {
        #expect(StyleResolutionContext.display != StyleResolutionContext.download)
    }
}
