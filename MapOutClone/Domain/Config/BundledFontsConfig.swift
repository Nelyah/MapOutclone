import Foundation

/// Configuration for bundled font glyphs.
///
/// Provides local file URL for the "glyphs" property in style JSON,
/// allowing text labels to render offline without network requests.
enum BundledFontsConfig {
    /// Name of the fonts directory in the bundle.
    static let fontDirectoryName = "fonts"

    /// Font stacks used by the liberty style.
    static let fontStacks = ["Noto Sans Regular", "Noto Sans Italic", "Noto Sans Bold"]

    /// Character ranges bundled (0-1023):
    /// - Supported: Latin scripts (English, French, German, Spanish, etc.)
    /// - Partial: Greek, Cyrillic, Arabic
    /// - Not Supported: CJK (Chinese, Japanese, Korean), Vietnamese, Emoji
    ///
    /// Future Work: Expand to 0-2047 if users report missing glyphs for non-Latin place names
    static let bundledRanges = ["0-255", "256-511", "512-767", "768-1023"]

    /// Returns true if bundled fonts are available.
    static var hasBundledFonts: Bool {
        guard let fontsPath = Bundle.main.path(forResource: fontDirectoryName, ofType: nil) else {
            return false
        }
        let testPath = (fontsPath as NSString).appendingPathComponent("Noto Sans Regular")
        return FileManager.default.fileExists(atPath: testPath)
    }

    /// Returns the local glyphs URL template for style JSON.
    /// Format: file:///path/to/bundle/fonts/{fontstack}/{range}.pbf
    static var localGlyphsURLTemplate: String? {
        guard let fontsPath = Bundle.main.path(forResource: fontDirectoryName, ofType: nil) else {
            return nil
        }
        return "file://\(fontsPath)/{fontstack}/{range}.pbf"
    }
}
