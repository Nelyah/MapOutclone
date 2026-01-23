# MapLibre Native iOS: Issues, Pitfalls, and Recommended Architecture

This document summarizes the issues encountered with MapLibre Native iOS (v6.22.1) for rendering layers, offline storage, and caching. It provides an architecture plan to avoid these pitfalls going forward.

---

## Summary of Issues Encountered

### 1. Style File Caching & Cache Key Matching

**Problem:** MLNOfflineStorage uses the style file URL (including timestamp/modification date) as part of its cache key. Regenerating a style file creates a new cache key, causing downloaded tiles to become inaccessible.

**Evidence in Code:**
```swift
// MapStyleManager - Style caching logic
// "Regenerating changes file timestamp which breaks MLNOfflineStorage cache key matching"
let modifiedStyleURL = cacheDirectory.appendingPathComponent("style-\(cacheKey).json")

// Return existing file if valid - don't regenerate!
if FileManager.default.fileExists(atPath: modifiedStyleURL.path) {
    if let _ = try? JSONSerialization.jsonObject(with: data) {
        return modifiedStyleURL  // Re-use existing file
    }
}
```

**Impact:** Downloads would complete successfully, but tiles wouldn't render because the display style's cache key didn't match the download style's cache key.

---

### 2. Programmatic Layer Addition is Unreliable

**Problem:** Adding layers programmatically via `MLNStyle.addLayer()` after style loading can be unreliable. Layers may not render even when:
- The source exists
- The layer is added without errors
- Verification shows the layer in `style.layers`

**Evidence:** The `addContourLayers` function was refactored from programmatic layer addition to just verification, with layers now defined in the style JSON.

**Current Workaround:** Define all layers in the style JSON file itself, not programmatically:
```swift
// StyleJSONBuilder - Style generation
// "This ensures source and layers are both in JSON, which MapLibre handles reliably."
```

---

### 3. mbtiles:// URL Handling

**Problem:** `mbtiles://` URLs cannot be fetched during offline pack downloads. If the style JSON contains an mbtiles:// source, downloads fail with network errors.

**Solution:** The MBTiles source must be added programmatically AFTER style loads:
```swift
// MapLayerConfigurator.swift - addBundledMBTilesLayers(to:)
// "(not included in style JSON to avoid mbtiles:// URL issues during downloads)"
let mbtilesSource = MLNVectorTileSource(
    identifier: config.sourceID,
    tileURLTemplates: [config.mbtilesURL.absoluteString],
    options: [.maximumZoomLevel: NSNumber(value: config.maxZoom)]
)
style.addSource(mbtilesSource)
```

**Complexity:** This creates a split architecture where:
- Base layers (zoom 0-6) reference the programmatic mbtiles source
- Online layers (zoom 7+) reference remote tile URLs
- Layer IDs must be duplicated with different sources

---

### 4. Layer Visibility vs Data Availability

**Problem:** Zoom-constrained layers (e.g., contours at minZoom=9) require:
1. Data to be downloaded at the appropriate zoom levels
2. Style layers to be visible at those zoom levels
3. The current map zoom to be within the layer's range

**Issue:** These three concerns are handled in different places:
- Download zoom range: OfflineManager
- Layer minzoom/maxzoom: Style JSON
- Current display zoom: MapView

**Result:** Layers can appear to "not work" when any one of these is misconfigured.

---

### 5. Offline Network Blocking Timing

**Problem:** When network blocking is enabled (offline mode), `MLNNetworkConfigurationDelegate.willSend()` is only called for tiles NOT in cache. If a tile is requested that wasn't downloaded, it's blocked and appears blank.

**Evidence in logs:**
```
🗻 CONTOUR REQUEST: blocking=true, url=...
❌ CONTOUR NOT IN CACHE (blocking): ...
```

**Implication:** You can't know if tiles are missing until the user pans to that area and sees blank spots.

---

### 6. Layer ID Naming Inconsistencies

**Problem:** Different parts of the codebase use different layer ID conventions, causing verification logic to fail.

**Example from logs:**
- Layer verification: `contour=true, index=true, labels=true` (layers exist)
- POST-ADD CHECK: `layers=` (empty - because filter is wrong)

**Bug in MapView.swift:183-187:**
```swift
// Filters for "contour-" prefix, but layers are named "contour", "contour_index"
let contourLayerIDs = style.layers
    .compactMap { $0.identifier }
    .filter { $0.hasPrefix("contour-") }  // BUG: should be "contour"
```

---

### 7. Style JSON Generation Consolidated

**Previous Problem:** Multiple classes generated or modified style JSON in different ways.

**Solution (Implemented):** `StyleJSONBuilder` centralizes all JSON generation:
- `contourSourceJSON(using:)` - Contour source definition
- `contourLayersJSON(using:)` - Contour layer definitions with LayerID consistency
- `buildRasterStyle(...)` - Complete raster style with optional contours
- `buildContourOnlyStyle(using:)` - Minimal contour-only style
- `buildStyle(base:overlays:configuration:)` - Unified style builder for all style types

Supporting components:
- `BaseLayerInjector` - Injects base layers for bundled MBTiles (zoom 0-6)
- `BundledTilesConfig` - Configuration for bundled tile files
- `RasterStyleBuilder` delegates to `StyleJSONBuilder`

---

## Current Architecture Problems

```
┌─────────────────────────────────────────────────────────────────┐
│                     CURRENT ARCHITECTURE                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌──────────────────┐     ┌──────────────────────────────┐     │
│  │ StyleJSONBuilder │────▶│ Style JSON (cached file)     │     │
│  │  - buildStyle()  │     │ - Sources                    │     │
│  │  - Overlay layers│     │ - Layers (base + online)     │     │
│  └──────────────────┘     │ - Contour/hillshade layers   │     │
│           │               └──────────────────────────────┘     │
│           │                                                     │
│  ┌──────────────────┐                                          │
│  │ BaseLayerInjector│  Injects -base layers for zoom 0-6       │
│  │ BundledTilesConfig│  MBTiles configuration                   │
│  └──────────────────┘                                          │
│           │                                                     │
│           ▼                                                     │
│  ┌──────────────────┐     ┌──────────────────────────────┐     │
│  │MapLayerConfigurator────▶│ Post-load modifications     │     │
│  │  - MBTiles source│     │ - Add mbtiles source        │     │
│  │  - Hillshade DEM │     │ - Add hillshade DEM source  │     │
│  └──────────────────┘     └──────────────────────────────┘     │
│           │                                                     │
│           ▼                                                     │
│  ┌──────────────────┐                                          │
│  │  MapView.swift   │  Coordinator receives didFinishLoading   │
│  │  - Call config   │  and chains all the above                │
│  └──────────────────┘                                          │
│                                                                 │
│  IMPROVEMENTS:                                                  │
│  - Centralized style generation in StyleJSONBuilder            │
│  - Clear separation: JSON vs programmatic modifications        │
│  - Base layer injection for bundled tiles (zoom 0-6)           │
│  - PostLoadModifier protocol documents why things are post-load│
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## Recommended Architecture

### Principle 1: Single Source of Truth for Style

All style configuration should flow through a single `MapStyleService` that:
- Generates complete, valid style JSON files
- Tracks style file versions/hashes for cache key stability
- Handles both online and offline style variations

```
┌─────────────────────────────────────────────────────────────────┐
│                    PROPOSED ARCHITECTURE                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌────────────────────────────────────────────────────────┐    │
│  │                   MapStyleService                       │    │
│  │  (Single source of truth for all style configuration)  │    │
│  ├────────────────────────────────────────────────────────┤    │
│  │                                                         │    │
│  │  Properties:                                            │    │
│  │  - styleVersion: String (for cache key stability)       │    │
│  │  - cachedStyleURL: URL? (immutable once created)        │    │
│  │                                                         │    │
│  │  Methods:                                               │    │
│  │  - getStyleURL() -> URL                                 │    │
│  │  - invalidateCache() // Only when version changes       │    │
│  │                                                         │    │
│  └────────────────────────────────────────────────────────┘    │
│                          │                                      │
│                          ▼                                      │
│  ┌────────────────────────────────────────────────────────┐    │
│  │                  StyleConfiguration                     │    │
│  │           (Declarative style specification)            │    │
│  ├────────────────────────────────────────────────────────┤    │
│  │                                                         │    │
│  │  - sources: [SourceConfiguration]                       │    │
│  │  - layers: [LayerConfiguration]                         │    │
│  │  - layerGroups: [LayerGroup] (for organization)        │    │
│  │                                                         │    │
│  │  Methods:                                               │    │
│  │  - toJSON() -> Data                                     │    │
│  │  - hash() -> String (for cache key)                     │    │
│  │                                                         │    │
│  └────────────────────────────────────────────────────────┘    │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### Principle 2: Minimize Post-Load Modifications

**Rule:** Only add sources/layers programmatically when absolutely necessary (e.g., mbtiles:// URLs).

**Implementation:**
- All layers that CAN be in JSON SHOULD be in JSON
- Document every programmatic addition with the reason why
- Use a `PostLoadModifier` protocol to make additions explicit:

```swift
protocol PostLoadModifier {
    /// Why this modification can't be in the style JSON
    var reason: String { get }

    /// Apply the modification after style loads
    func apply(to style: MLNStyle)
}

struct MBTilesSourceModifier: PostLoadModifier {
    let reason = "mbtiles:// URLs cannot be fetched during offline downloads"

    func apply(to style: MLNStyle) {
        // Add mbtiles source
    }
}
```

### Principle 3: Explicit Layer Lifecycle

Track layers through their entire lifecycle:

```swift
enum LayerState {
    case definedInJSON(layerID: String)
    case addedProgrammatically(layerID: String, reason: String)
    case pendingRemoval(layerID: String)
}

class LayerRegistry {
    private var layers: [String: LayerState] = [:]

    func register(layerID: String, state: LayerState)
    func verify(in style: MLNStyle) -> [LayerVerificationResult]
}
```

### Principle 4: Decouple Download and Display Styles

Instead of using the same style URL for both download and display (which couples cache keys), use:

```swift
struct StylePair {
    /// Style URL for downloads - optimized for tile fetching
    let downloadStyleURL: URL

    /// Style URL for display - may have additional visual layers
    let displayStyleURL: URL

    /// Shared cache prefix to ensure tiles are shared
    let cacheKeyPrefix: String
}
```

**Note:** This requires investigation into MLNOfflineStorage's cache key algorithm to ensure tiles downloaded with one style are accessible with another.

### Principle 5: Standardized Layer Naming

Adopt a consistent naming convention:

```swift
enum LayerNamespace: String {
    case contour = "contour"
    case hillshade = "hillshade"
    case base = "base"
    case overlay = "overlay"
}

struct LayerID {
    let namespace: LayerNamespace
    let name: String
    let variant: String? // e.g., "minor", "major", "label"

    var identifier: String {
        [namespace.rawValue, name, variant]
            .compactMap { $0 }
            .joined(separator: "_")
    }
}

// Usage:
let contourMinor = LayerID(namespace: .contour, name: "line", variant: "minor")
// Results in: "contour_line_minor"
```

---

## Migration Plan

### Phase 1: Standardize Layer IDs ✅ COMPLETED
1. ✅ Created `LayerID` struct with namespacing (`LayerID.swift`)
2. ✅ Updated all layer references to use standardized IDs
3. ✅ Fixed verification code to use consistent prefixes (`contour` not `contour-`)
4. ✅ Created `LayerRegistry.swift` for layer verification utilities
5. ✅ Added `LayerIDTests.swift`

### Phase 2: Explicit Post-Load Modifications ✅ COMPLETED
1. ✅ Introduced `PostLoadModifier` protocol (`PostLoadModifier.swift`)
2. ✅ Migrated `MapLayerConfigurator` methods to modifiers
3. ✅ Created `MBTilesSourceModifier` and `HillshadeModifier`
4. ✅ Each modifier documents why it cannot be in JSON
5. ✅ Added `PostLoadModifierTests.swift`

### Phase 3: Consolidate Style Generation ✅ COMPLETED
1. ✅ Created `StyleJSONBuilder` service centralizing all JSON generation
2. ✅ Migrated `OfflineStyleLoader` and `RasterStyleBuilder` to use it
3. ✅ Removed dead `ContourStyleBuilder` (functionality in StyleJSONBuilder)
4. ✅ Added `StyleJSONBuilderTests.swift`

### Phase 4: Standardize Source IDs ✅ COMPLETED
1. ✅ Created `SourceID` struct with predefined constants
2. ✅ Updated all source references throughout codebase
3. ✅ Added source ID tests to `LayerIDTests.swift`

---

## Testing Strategy

### Unit Tests
- Style JSON generation produces valid JSON
- Layer IDs follow naming conventions
- Cache key stability (same config = same hash)

### Integration Tests
- Layers defined in JSON render correctly
- Post-load modifications apply successfully
- Offline tiles accessible with display style

### Visual Verification
- Screenshot tests at key zoom levels
- Verify layers appear in correct order
- Check layer visibility at zoom boundaries

---

## Key Takeaways

1. **MapLibre prefers JSON-defined layers over programmatic additions**
2. **Style file URLs are cache keys - don't regenerate unnecessarily**
3. **mbtiles:// sources must be added programmatically**
4. **Standardize layer naming to avoid verification bugs**
5. **Centralize style generation to reduce inconsistencies**
6. **Document every programmatic modification with its reason**

---

## References

- MapLibre Native iOS: https://github.com/maplibre/maplibre-native
- MLNOfflineStorage documentation
- Project files: `StyleJSONBuilder.swift`, `BaseLayerInjector.swift`, `BundledTilesConfig.swift`, `MapLayerConfigurator.swift`, `MapView.swift`
