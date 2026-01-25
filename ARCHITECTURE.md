# Architecture Mental Model

> **Purpose:** Compact reference for understanding this codebase quickly.
> Read this first before diving into code.

## The One-Sentence Summary

Offline-first hiking map app: users download map regions, everything works without network.

## Core User Flow

```
User selects grid cells → GridSelectionManager calculates tiles
                       → OfflineManager downloads via MLNOfflineStorage
                       → OfflineNetworkBlocker enforces offline-only after download
                       → MapStyleManager generates style with user's layer preferences
```

## The Golden Rule

**Network is blocked by default.** The app assumes offline operation. Downloads are explicit user actions, not background fetches.

## Layer Architecture (Dependencies Point Inward)

```
┌─────────────────────────────────────────────────────┐
│  Views (SwiftUI)                                    │
│  ContentView, MapView, GridDownloadView             │
├─────────────────────────────────────────────────────┤
│  ViewModels (@MainActor @Observable)                │
│  OfflineManager, MapStyleManager, GridSelectionManager │
├─────────────────────────────────────────────────────┤
│  Domain (Business Logic)                            │
│  Models, Protocols, Services, Overlays              │
├─────────────────────────────────────────────────────┤
│  Data (Persistence)                                 │
│  FileOfflineRegionRepository, FileTrailRepository   │
└─────────────────────────────────────────────────────┘
```

## Key Abstractions

| Abstraction | Purpose | Example |
|-------------|---------|---------|
| **StyleOverlay** | Optional map layers (contours, trails) | `ContourOverlay`, `TrailsOverlay` |
| **PostLoadModifier** | Programmatic changes after style loads | `MBTilesSourceModifier` |
| **Repository** | Data persistence abstraction | `OfflineRegionRepository` |
| **LayerID/SourceID** | Type-safe MapLibre identifiers | `LayerID.contour.lines` |

## Quick Navigation

| Task | Start Here |
|------|------------|
| Add new map layer | `Domain/Models/LayerID.swift` → `StyleJSONBuilder` |
| Add overlay toggle | `MapLayerConfiguration` → `StyleOverlay` → `OverlayRegistry` |
| Fix offline download | `OfflineManager` → `OfflineNetworkBlocker` |
| Add data persistence | `Domain/Protocols/` → `Data/Repositories/` |
| Fix trail features | `TrailRepository` → `TrailsOverlay` → `OverpassQueryService` |
| Modify style generation | `StyleJSONBuilder` → `MapStyleManager` |

## Critical Patterns

### 1. Overlay Registration
All overlays must be registered in `OverlayRegistry`:
- `jsonOverlays()` - Contribute to style JSON (ContourOverlay, TrailsOverlay)
- `programmaticOverlays()` - Created after style loads (HillshadeOverlay)

### 2. PostLoadModifier Requirement
If something CAN be in style JSON, it MUST be. PostLoadModifier is only for:
- `mbtiles://` URLs (can't be fetched during offline pack creation)
- DEM sources (require programmatic encoding type)

### 3. Style File Caching
Style files are cached by `MapLayerConfiguration.cacheKey`. Never regenerate unnecessarily - timestamp changes break MLNOfflineStorage cache matching.

### 4. Download vs Render Styles
- **Download style:** Minimal, includes all tile sources for caching
- **Render style:** Full, includes overlays based on user preferences

## Data Flow Diagrams

### Offline Download
```
GridSelectionManager.effectiveSelection
    → OfflineManager.downloadRegions()
    → MapStyleManager.downloadStyleURL (minimal style)
    → MLNOfflineStorage.addPack()
    → NotificationCenter progress updates
    → OfflineManager+DownloadTracking observes
    → FileOfflineRegionRepository.saveRegions()
    → OverpassQueryService.fetchTrails() (parallel)
    → FileTrailRepository.saveTrails()
```

### Map Rendering
```
MapStyleManager.currentRenderStyleURL
    → StyleJSONBuilder.buildStyle()
    → BaseLayerInjector.injectBaseLayers() (bundled tiles)
    → OverlayRegistry.jsonOverlays() filtered by MapLayerConfiguration
    → StyleFileManager caches result
    → MapView sets styleURL
    → MapLayerConfigurator.applyPostLoadModifications()
    → MBTilesSourceModifier adds bundled source
    → HillshadeOverlay.applyAfterLoad() (programmatic DEM)
```

## Non-Obvious Decisions

See the ADR table in CLAUDE.md for detailed rationales. Key decisions:
- Offline-first: Network blocked by default (ADR-001)
- PostLoadModifier only when JSON won't work (ADR-002)
- StyleOverlay for optional map layers (ADR-003)
- File-based repositories over SwiftData (ADR-004)
- Contours offline-only: Enforces offline-first model
- Bundled tiles at zoom 0-6: Provides world context without downloading everything

## Testing Strategy

| Test Type | Target | Speed |
|-----------|--------|-------|
| Unit tests | `MapOutCloneUnitTests` | Fast (~5s) |
| Integration | `MapOutCloneTests` | Slow (~30s) |

**Rule:** Always run unit tests first. Integration tests only when testing MapLibre/UI.

## Common Mistakes to Avoid

1. **Adding network calls without considering offline mode** - Check OfflineNetworkBlocker
2. **Creating programmatic layers when JSON would work** - They won't survive style changes
3. **Regenerating style files unnecessarily** - Breaks cache matching
4. **Forgetting to register overlays** - Must be in OverlayRegistry
5. **Using raw strings for layer/source IDs** - Use LayerID/SourceID types
