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

    /// Character ranges bundled (0-2047):
    /// - Supported: Latin scripts, Greek, Cyrillic, Arabic, Hebrew, Thai, and more
    /// - Not Supported: CJK (Chinese, Japanese, Korean beyond basic), Emoji, high Unicode ranges
    ///
    /// Note: MapLibre may request high ranges (e.g., 60416-60671 in Private Use Area)
    /// for advanced typography. These will fall back to network if available.
    static let bundledRanges = [
        "0-255", "256-511", "512-767", "768-1023",
        "1024-1279", "1280-1535", "1536-1791", "1792-2047",
    ]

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

    /// Short hash of the bundle path for cache invalidation.
    ///
    /// When the app is reinstalled, it gets a new bundle UUID, which changes
    /// the file:// URL embedded in cached styles. This hash ensures the
    /// cache is invalidated when the bundle path changes.
    static var bundlePathHash: String {
        guard let path = Bundle.main.path(forResource: fontDirectoryName, ofType: nil) else {
            return "none"
        }
        // Use first 8 chars of hash for brevity
        let hash = path.hashValue
        return String(format: "%08x", abs(hash))
    }
}
