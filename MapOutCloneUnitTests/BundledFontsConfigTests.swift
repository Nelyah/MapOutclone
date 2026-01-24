import Testing

@Suite("BundledFontsConfig Tests")
struct BundledFontsConfigTests {
    @Test("Local glyphs URL template has correct format")
    func localGlyphsURLTemplateFormat() {
        // This test passes if bundle contains the fonts directory,
        // otherwise localGlyphsURLTemplate is nil which is valid
        if let template = BundledFontsConfig.localGlyphsURLTemplate {
            #expect(template.hasPrefix("file://"))
            #expect(template.contains("{fontstack}"))
            #expect(template.contains("{range}.pbf"))
        }
    }

    @Test("Font stacks match liberty style requirements")
    func fontStacksMatchStyle() {
        let expected = ["Noto Sans Regular", "Noto Sans Italic", "Noto Sans Bold"]
        #expect(BundledFontsConfig.fontStacks == expected)
    }

    @Test("Bundled ranges cover basic Latin")
    func bundledRangesCoverBasicLatin() {
        #expect(BundledFontsConfig.bundledRanges.contains("0-255"))
        #expect(BundledFontsConfig.bundledRanges.count == 8, "Should bundle 8 ranges (0-2047)")
    }
}
