# ADR-003: StyleOverlay Pattern

## Status
Accepted

## Context
The app supports optional map layers (contours, hillshade, trails) that users can toggle on/off. These need to integrate with both:
- Style JSON generation (for layers that can be defined in JSON)
- Post-load programmatic creation (for layers requiring runtime setup)

## Decision
Introduce `StyleOverlay` protocol with two application modes:

```swift
protocol StyleOverlay {
    var overlayID: String { get }

    // For JSON-capable overlays
    func sourcesJSON() -> [[String: Any]]
    func layersJSON() -> [[String: Any]]

    // For programmatic-only overlays
    func applyAfterLoad(to style: MLNStyle)
}
```

Overlays are categorized via `OverlayRegistry`:
- `jsonOverlays()` - ContourOverlay, TrailsOverlay (contribute to style JSON)
- `programmaticOverlays()` - HillshadeOverlay (requires DEM source creation)

## Consequences

### Positive
- Unified abstraction for all optional layers
- Clear distinction between JSON vs programmatic overlays
- Central registry enables easy addition of new overlays
- `MapLayerConfiguration` toggles map cleanly to overlay visibility

### Negative
- Two application paths (JSON vs programmatic) add complexity
- Must remember to register new overlays in OverlayRegistry

## Related
- `MapOutClone/Domain/Protocols/StyleOverlay.swift`
- `MapOutClone/Domain/Services/OverlayRegistry.swift`
- `MapOutClone/Domain/Services/Overlays/ContourOverlay.swift`
- `MapOutClone/Domain/Services/Overlays/HillshadeOverlay.swift`
- `MapOutClone/Domain/Services/Overlays/TrailsOverlay.swift`
