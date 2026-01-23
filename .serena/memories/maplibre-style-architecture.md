# MapLibre Style & Layer Architecture

## Overview

This project uses a centralized architecture for MapLibre style and layer management to avoid common pitfalls with caching, programmatic modifications, and inconsistent identifiers.

## Core Components

### 1. Type-Safe Identifiers

**`LayerID`** (`MapOutClone/Domain/Models/LayerID.swift`)
- Provides type-safe layer identifiers with namespacing
- Namespaces: `.contour`, `.hillshade`, `.base`
- Predefined IDs: `.contour`, `.contourIndex`, `.contourLabel`, `.hillshade`
- Use `LayerID.*.identifier` for string values

**`SourceID`** (same file)
- Type-safe source identifiers
- Predefined IDs: `.openmaptiles`, `.openmaptilesBase`, `.contours`, `.terrainDEM`, `.rasterTiles`

### 2. PostLoadModifier Protocol

**`PostLoadModifier`** (`MapOutClone/Domain/Protocols/PostLoadModifier.swift`)
- Formalizes programmatic modifications that cannot be in style JSON
- Each modifier documents its `reason` (why it can't be in JSON)
- Registered in `MapLayerConfigurator.modifiers` array

**Current modifiers:**
- `MBTilesSourceModifier` - Adds mbtiles:// source (can't be downloaded)
- `HillshadeModifier` - Adds terrain DEM source (requires programmatic MLNRasterDEMSource)

### 3. StyleJSONBuilder Service

**`StyleJSONBuilder`** (`MapOutClone/Domain/Services/StyleJSONBuilder.swift`)
- Centralizes all style JSON generation
- Uses LayerID and SourceID for consistency
- Methods:
  - `contourSourceJSON(using:)` - Contour source definition
  - `contourLayersJSON(using:)` - Contour layer definitions
  - `buildRasterStyle(tileURL:name:includeContours:)` - Complete raster style
  - `buildContourOnlyStyle(using:)` - Minimal contour-only style

## Key Patterns

### Style Lifecycle

1. **Style JSON Creation** (`StyleJSONBuilder.buildStyle()`)
   - Load bundled style JSON or use raster base
   - Inject base layers for bundled MBTiles (zoom 0-6) via `BaseLayerInjector`
   - Apply overlay layers (contours, hillshade, trails) per configuration
   - Cache to file with stable filename (cache key stability!)

2. **Post-Load Modifications** (`MapLayerConfigurator.applyPostLoadModifications(to:)`)
   - Called after style finishes loading
   - Applies all registered PostLoadModifiers
   - Each modifier is idempotent (checks if already applied)

### Layer Naming Conventions

- Contour layers: `contour`, `contour_index`, `contour_label` (underscore pattern)
- Base layers: `{original}-base` suffix (dash pattern)
- Hillshade: `hillshade`

### Why Certain Things Must Be Programmatic

| Modification | Reason |
|--------------|--------|
| MBTiles source | `mbtiles://` URLs cannot be fetched during offline pack downloads |
| Hillshade layer | Requires `MLNRasterDEMSource` with specific encoding type (Terrarium) |

## MapLibre Pitfalls to Avoid

1. **Cache Key Sensitivity**: Never regenerate style files unnecessarily - timestamp changes break MLNOfflineStorage cache matching
2. **Programmatic Layers**: Programmatically added layers may not survive style changes - prefer JSON-defined layers
3. **Source Before Layers**: Sources must exist before layers reference them
4. **Layer Ordering**: Insert layers at specific positions (e.g., hillshade below symbols)

## File Locations

- Layer/Source IDs: `MapOutClone/Domain/Models/LayerID.swift`
- PostLoadModifier protocol: `MapOutClone/Domain/Protocols/PostLoadModifier.swift`
- Modifier implementations: `MapOutClone/Utilities/PostLoadModifiers/`
- Style JSON builder: `MapOutClone/Domain/Services/StyleJSONBuilder.swift`
- Layer verification: `MapOutClone/Utilities/LayerRegistry.swift`
- Main configurator: `MapOutClone/Utilities/MapLayerConfigurator.swift`

## Adding New Layers

1. Add `LayerID` constant with appropriate namespace
2. If source needed, add `SourceID` constant
3. If can be in JSON: Add to `StyleJSONBuilder.contourLayersJSON()` or similar
4. If must be programmatic: Create new `PostLoadModifier` with documented reason

## Tests

- `MapOutCloneUnitTests/LayerIDTests.swift` - ID consistency
- `MapOutCloneUnitTests/PostLoadModifierTests.swift` - Modifier properties
- `MapOutCloneUnitTests/StyleJSONBuilderTests.swift` - JSON generation
