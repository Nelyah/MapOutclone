# ADR-007: Thunderforest Vector PBF Extension Support

## Status
Accepted

## Context
Downloads were getting stuck at ~88% completion. Investigation revealed that Thunderforest contour tiles use the `.vector.pbf` extension rather than the standard `.pbf`:

```
https://a.tile.thunderforest.com/thunderforest.outdoors-v2/10/535/360.vector.pbf
```

The `TileURLParser` utility only supported common extensions (`.pbf`, `.png`, `.mvt`, `.jpg`, `.jpeg`, `.webp`). When parsing failed for `.vector.pbf` URLs, the per-region tile filter in `OfflineNetworkBlocker.shouldAllowTile()` returned `false`, blocking these tiles even during active downloads.

## Decision
Added `.vector.pbf` to `TileURLParser.supportedExtensions` array, placed **before** `.pbf` to ensure the longer extension matches first (since matching uses `hasSuffix`).

```swift
private static let supportedExtensions = [
    ".vector.pbf", ".pbf", ".png", ".mvt", ".jpg", ".jpeg", ".webp",
]
```

## Consequences

### Positive
- Thunderforest contour tiles now download correctly
- Per-region filtering works for all tile types
- Downloads complete successfully

### Negative
- Must remember to check extension ordering when adding new formats
- Tile providers may use other non-standard extensions in the future

## Related
- `MapOutClone/Utilities/TileURLParser.swift` - Extension parsing logic
- `MapOutClone/Utilities/OfflineNetworkBlocker.swift` - Per-region tile filtering
- `MapOutClone/Domain/Services/ThunderforestContourProvider.swift` - Contour tile source
