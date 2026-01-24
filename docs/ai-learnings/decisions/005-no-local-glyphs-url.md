# ADR-005: Do Not Use Local file:// URLs for MapLibre Glyphs

## Status
Accepted

## Context
We attempted to enable fully offline font rendering by bundling PBF glyph files and replacing the remote glyphs URL in style JSON with a local `file://` URL:

```swift
// This code broke ALL vector layer rendering:
if case .vector = base, let localGlyphsURL = BundledFontsConfig.localGlyphsURLTemplate {
    styleDict["glyphs"] = localGlyphsURL  // file:///path/to/bundle/fonts/{fontstack}/{range}.pbf
}
```

This caused a critical bug where base tiles (water, roads, cities, labels) completely failed to render, showing only hillshade/contours.

## Decision
**Keep the remote glyphs URL from the original style.** Do not replace it with a local `file://` URL.

The remote URL in the liberty style:
```
https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf
```

## Rationale

### Why file:// URLs Don't Work
1. **MapLibre iOS has issues with `file://` URLs for glyphs** - This is a known but poorly documented limitation
2. **Silent failure cascade** - When glyph loading fails, MapLibre doesn't just skip text labels; it fails to render ALL vector layers
3. **No error messages** - The failure is completely silent, making debugging extremely difficult

### Why Remote URLs Are Fine for Offline
1. **Font glyphs are automatically cached during offline region downloads** - MapLibre includes fonts in offline packs
2. **Only common Unicode ranges are needed** - The basic Latin ranges (0-2047) cover most Western language labels
3. **Offline regions work without network** - Once downloaded, the cached glyphs serve text rendering

### What We Tried (All Failed)
- Renaming font directories to remove spaces
- Creating URL-encoded symlinks
- Different path formats

## Consequences

### Positive
- Vector tiles render correctly
- Offline regions still work (fonts cached in pack)
- No bundled font files needed in app (can keep for future if MapLibre fixes this)
- Simpler codebase (deleted BundledFontsConfig)

### Negative
- First-time rendering (before any offline download) requires network for fonts
- If user views an area outside downloaded regions, font loading needs network

## Related
- `MapOutClone/Domain/Services/StyleBuilders/StyleJSONBuilder+UnifiedStyle.swift` - Comment explains this decision
- [GitHub Issue #1366](https://github.com/maplibre/maplibre-native/issues/1366) - Blank maps with local files
- [About Text Rendering in MapLibre](https://oliverwipfli.ch/about-text-rendering-in-maplibre-2023-10-17/)

## Debugging Notes
The bug was found via git bisect:
- Commit `2abc336` ("feat: replace remote glyphs URL with local bundle path") broke rendering
- Commit `c3c87cc` (before the change) worked correctly
- Temporarily disabling the glyphs replacement confirmed the root cause
