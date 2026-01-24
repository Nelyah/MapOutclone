# ADR-002: PostLoadModifier Pattern

## Status
Accepted

## Context
Some map style configurations cannot be expressed in static JSON:
- `mbtiles://` URLs cannot be fetched by MapLibre during offline pack downloads
- DEM (Digital Elevation Model) sources require programmatic encoding type specification

## Decision
Introduce `PostLoadModifier` protocol for programmatic modifications that must happen after style loads:

```swift
protocol PostLoadModifier {
    var reason: String { get }  // Documents WHY this can't be JSON
    func apply(to style: MLNStyle)
}
```

Key rules:
1. **If it CAN be in JSON, it MUST be** - PostLoadModifier is the exception, not the rule
2. Every modifier must document its `reason`
3. Modifiers are registered in `MapLayerConfigurator.modifiers` array
4. Applied after style finishes loading via `mapViewDidFinishLoadingStyle`

## Consequences

### Positive
- Clear separation of JSON-capable vs programmatic-only modifications
- Self-documenting: reason field explains why each modifier exists
- Centralized application point in MapLayerConfigurator

### Negative
- Programmatic layers may not survive style changes (known MapLibre limitation)
- Additional complexity vs pure JSON styles

## Related
- `MapOutClone/Domain/Protocols/PostLoadModifier.swift`
- `MapOutClone/Utilities/PostLoadModifiers/MBTilesSourceModifier.swift`
- `MapOutClone/Utilities/MapLayerConfigurator.swift`
