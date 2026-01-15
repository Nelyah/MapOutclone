# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## VERY IMPORTANT NOTES - ALWAYS RESPECT

- ALL functions MUST have docstrings describing them
- Keep changes minimal and focused. Prefer existing conventions and keep instructions actionable.
- Never remove TODO comments unless the TODO has been fully addressed.
- If you think that what you are being asked is a bad idea, stop and say so. Explain why.
- If you think the user is missing something, let them know.
- NEVER EVER EVER commit with `--no-verify`. If there are issues, you need to fix them before commiting
- NEVER disable swiftlint warnings without asking first

- When you encounter flaky tests (=sometimes working, sometimes not), do the following:
    - Look at the flaky test, and fix it. It may require being run multiple times
- Always use Context7 when you need code generation, setup/configuration steps, or library/API documentation.
- Prefer unit tests over UI tests
    - When designing a solution, make sure it is unit testable
- Initialise Serena and figure out what it can do
- When fixing bugs, start with a test that reproduces the bug (and fails) BEFORE you fix the bug.
  Then you can fix the bug and verify it's fixed with the test that should now pass. (Test Driven Development)

## Build Commands

```bash
# Build the app
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build
```

## Testing

### ALWAYS Run Unit Tests First

**IMPORTANT:** When running tests, ALWAYS prioritize `MapOutCloneUnitTests` first. These tests are fast (~5-10 seconds) because they don't require simulator startup or app bundle loading. Only run integration tests when needed.

### Two Test Targets

| Target | Purpose | Speed | When to Use |
|--------|---------|-------|-------------|
| `MapOutCloneUnitTests` | Pure logic tests (models, services, view models) | Fast (~5-10s) | ALWAYS run first |
| `MapOutCloneTests` | Integration tests requiring MapLibre/app context | Slow (~30-60s) | When testing UI or MapLibre integration |

### Test Commands

```bash
# PREFERRED: Fast unit tests (no simulator startup needed)
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test

# Integration tests (requires full simulator - use sparingly)
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test

# Run a single test file from unit tests
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/GridCellTests

# Run a single test file from integration tests
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneTests/MapViewTests
```

### Which Tests Go Where?

**MapOutCloneUnitTests** (hostless, no MapLibre):
- Model tests (GridCell, CoordinateBounds, OfflineRegion, MapStyle)
- Service tests (TileSizeEstimator, GrayscaleOverlayService)
- ViewModel tests (GridSelectionManager, MapStyleManager)
- Provider tests (GridCellProvider)

**MapOutCloneTests** (app-hosted, has MapLibre):
- MapView tests requiring UIKit/MapLibre
- Integration tests with OfflineManager
- SwiftUI view tests
- Tests requiring app bundle resources

## Pre-commit Hooks (lefthook)

Commits trigger automatic checks via lefthook:
- **swiftformat** - Code formatting (Swift 5.9)
- **swiftlint --strict** - Strict linting
- **yamllint** - YAML validation
- **taplo check** - TOML validation

Run manually: `lefthook run pre-commit --all-files`

## Architecture

**Current State:** Minimal MVP with MapLibre map display.

**Target Architecture (Clean Architecture + MVVM):**
- **Presentation Layer:** SwiftUI views + ViewModels (`@MainActor ObservableObject`)
- **Domain Layer:** Business logic, repository protocols, domain models
- **Data Layer:** Repository implementations, SwiftData entities (use `Entity` suffix)

**Key Patterns:**
- Dependency injection via DIContainer singleton
- Repository pattern for data access
- SwiftData for persistence (Tour/Route entities)
- File-based JSON for Fog of War cell storage

**Map Integration:**
- MapLibre Native (v6.22.1) via SPM
- UIViewRepresentable wrapper for SwiftUI (`MapView.swift`)
- Demo tiles: `https://demotiles.maplibre.org/style.json`

### MapLibre Style & Layer Architecture

**Type-Safe Identifiers:**
- `LayerID` - Type-safe layer identifiers with namespacing (`.contour`, `.hillshade`, `.base`)
- `SourceID` - Type-safe source identifiers (`.contours`, `.terrainDEM`, `.openmaptiles`, etc.)
- Always use `LayerID.*.identifier` and `SourceID.*.identifier` for string values

**PostLoadModifier Pattern:**
- Programmatic modifications that cannot be in style JSON use `PostLoadModifier` protocol
- Each modifier documents its `reason` (why it can't be in JSON)
- Registered in `MapLayerConfigurator.modifiers` array
- Current modifiers: `MBTilesSourceModifier`, `HillshadeModifier`

**StyleJSONBuilder Service:**
- Centralizes all style JSON generation
- Methods: `contourSourceJSON()`, `contourLayersJSON()`, `buildRasterStyle()`, `buildContourOnlyStyle()`
- Both `OfflineStyleLoader` and `RasterStyleBuilder` delegate to it

**MapLibre Pitfalls to Avoid:**
1. **Cache Key Sensitivity**: Never regenerate style files unnecessarily - timestamp changes break MLNOfflineStorage cache matching
2. **Programmatic Layers**: Programmatically added layers may not survive style changes - prefer JSON-defined layers
3. **mbtiles:// URLs**: Cannot be fetched during offline pack downloads - must be added after style loads
4. **DEM Sources**: Require programmatic creation with specific encoding type

**Adding New Map Layers:**
1. Add `LayerID` constant with appropriate namespace
2. If source needed, add `SourceID` constant
3. If can be in JSON: Add to `StyleJSONBuilder`
4. If must be programmatic: Create new `PostLoadModifier` with documented reason

See `docs/MapLibre-Issues-And-Architecture.md` for detailed documentation.

### Test Framework

Uses Apple's modern `Testing` framework (not XCTest):

```swift
import Testing

@Suite("Feature Tests")
struct FeatureTests {
    @Test("Description")
    func testSomething() {
        #expect(condition)
    }
}
```

**Note:** Unit tests do NOT use `@testable import MapOutClone` - they compile sources directly.

## Project Vision

A hiking/mapping app cloning MapOut with additions:
- Full 3D terrain rendering (not just tilt effects)
- Multiple map layers (satellite, terrain, etc.)
- Fog of War exploration tracking with statistics
- GPS coordinate import
- Terrain type classification (mountains, cities, woods)
