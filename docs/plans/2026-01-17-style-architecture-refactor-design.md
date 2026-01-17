# Style Architecture Refactor Design

## Overview

Comprehensive refactor to address 10 architectural issues in the style/offline management system. The key insight is separating **download styles** (all sources for tile caching) from **render styles** (user-configurable layer visibility).

## Goals

1. Make layer configuration user-controllable (not hardcoded)
2. Download tiles once, render with any layer configuration
3. Convert static enums to injectable protocols for testability
4. Centralize style file management with stable cache keys
5. Consistent error handling with typed errors
6. Clear separation of concerns

## Core Concepts

### Download vs Render Separation

```
DOWNLOAD TIME (once per region)
• Download ALL available tile sources
• Use canonical style URL that never changes
• Tiles cached by MLNOfflineStorage

RENDER TIME (dynamic)
• User toggles layers on/off
• Style JSON regenerated with different layer visibility
• Same source URLs → tiles found in cache
```

### MapLayerConfiguration

User preferences for layer visibility, persisted and extensible:

```swift
struct MapLayerConfiguration: Equatable, Hashable, Codable {
    var contoursEnabled: Bool = true
    var hillshadeEnabled: Bool = true
    // Future: labelsEnabled, buildingsEnabled, etc.

    var cacheKey: String {
        "c\(contoursEnabled ? 1 : 0)_h\(hillshadeEnabled ? 1 : 0)"
    }
}
```

## Architecture

```
DIContainer
  └── MapStyleManager (@Observable, singleton)
        ├── currentStyle: MapStyle
        ├── layerConfiguration: MapLayerConfiguration
        ├── downloadStyleURL(for:) → URL  (all sources)
        └── renderStyleURL(for:) → URL    (filtered layers)
              │
              └── StyleFileManager
                    ├── Generates stable filenames
                    ├── Caches lazily
                    └── Validates before returning
                          │
                          └── StyleJSONBuilder (pure)
                                ├── buildDownloadStyle()
                                └── buildRenderStyle(config:)

OfflineManager ──uses──► downloadStyleURL()
MapView ──uses──► renderStyleURL()
```

## Files to Modify

| File | Action | Purpose |
|------|--------|---------|
| `Domain/Models/MapLayerConfiguration.swift` | NEW | User layer preferences |
| `Domain/Protocols/OfflineStyleLoading.swift` | NEW | Protocol for offline loader |
| `Domain/Protocols/RasterStyleBuilding.swift` | NEW | Protocol for raster builder |
| `Domain/Protocols/FileManaging.swift` | NEW | Protocol for file operations |
| `Domain/Protocols/BundleProviding.swift` | NEW | Protocol for bundle access |
| `Domain/Services/StyleFileManager.swift` | NEW | Style file lifecycle |
| `Domain/Services/StyleBuilders/DefaultOfflineStyleLoader.swift` | RENAME | From OfflineStyleLoader enum |
| `Domain/Services/StyleBuilders/DefaultRasterStyleBuilder.swift` | RENAME | From RasterStyleBuilder enum |
| `Domain/Services/StyleBuilders/StyleJSONBuilder.swift` | MODIFY | Add download/render modes |
| `ViewModels/MapStyleManager.swift` | MODIFY | Add layerConfig, download/render methods |
| `ViewModels/OfflineManager.swift` | MODIFY | Use downloadStyleURL |
| `DI/DIContainer.swift` | MODIFY | Wire new dependencies |
| `MapView.swift` | MODIFY | Use renderStyleURL, observe config changes |
| `Domain/Services/StyleProvider.swift` | DELETE | Merged into MapStyleManager |
| `Domain/Protocols/StyleProviding.swift` | DELETE | No longer needed |
| `Domain/Services/StyleBuilders/OfflineStyleStatusProvider.swift` | DELETE | Merged into MapStyleManager |
| `Domain/Protocols/OfflineStyleStatusProviding.swift` | DELETE | No longer needed |

## Key Behaviors

### Reactive Updates

When user toggles layer visibility:
1. `styleManager.layerConfiguration` changes
2. SwiftUI observes via @Observable
3. MapView.updateUIView called
4. New render style URL generated/cached
5. MapView loads new style
6. Tiles already cached, just rendered differently

### Efficient Caching

- Style JSONs are small (~10-50KB), cached per config
- Tile data (megabytes) stored once by MLNOfflineStorage
- Stable filenames: `{style}_{purpose}_{configHash}_v{schema}.json`
- Lazy generation: only create when first requested

### Error Handling

```swift
enum StyleResolutionError: Error {
    case missingStyleURL(style: MapStyle)
    case missingTileURL(style: MapStyle)
    case offlineStyleFileNotFound(expectedPath: URL)
    case offlineStyleFileCorrupted(path: URL, underlying: Error)
    case styleGenerationFailed(reason: String)
    case bundledResourceMissing(name: String)
}
```

All style resolution validates files before returning URLs.

## Testing Strategy

| Component | Mocking |
|-----------|---------|
| StyleJSONBuilder | None (pure) |
| DefaultOfflineStyleLoader | MockFileManager, MockBundle |
| DefaultRasterStyleBuilder | MockFileManager |
| StyleFileManager | MockFileManager |
| MapStyleManager | MockStyleFileManager |

## Migration Notes

- Existing offline regions remain valid (source URLs unchanged)
- Schema version bump invalidates style file caches (not tile caches)
- No user data migration needed
