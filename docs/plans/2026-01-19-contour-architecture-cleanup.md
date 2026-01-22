# Contour Architecture Cleanup Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Clean up architecture smells, dead code, and test quality issues introduced during contour rendering bug fixes.

**Architecture:** The contour rendering bug (unsupported font) was fixed but left behind debugging cruft, deprecated code paths, and test scaffolding. This plan removes dead code, restores production defaults, unifies overlay handling patterns, and cleans up tests.

**Tech Stack:** Swift, MapLibre Native, Swift Testing framework

---

## Task 1: Restore OfflineNetworkBlocker Production Default

**Files:**
- Modify: `MapOutClone/Utilities/OfflineNetworkBlocker.swift:26-27`

**Step 1: Fix the production default value**

Change line 26-27 from:
```swift
/// Backing storage for isBlockingEnabled.
/// DEBUG: Disabled to test contour rendering
private var _isBlockingEnabled: Bool = false
```

To:
```swift
/// Backing storage for isBlockingEnabled.
private var _isBlockingEnabled: Bool = true
```

**Step 2: Run unit tests to verify no regressions**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 3: Commit**

```bash
git add MapOutClone/Utilities/OfflineNetworkBlocker.swift
git commit -m "$(cat <<'EOF'
fix: restore network blocking default to true

The default was changed to false for debugging contour rendering.
Production apps must default to blocking enabled for offline mode.
EOF
)"
```

---

## Task 2: Remove TEST Comments from ContourOverlay

**Files:**
- Modify: `MapOutClone/Domain/Services/Overlays/ContourOverlay.swift:21-22, 39`

**Step 1: Remove TEST comment from requiresProgrammaticSource**

Change line 21-22 from:
```swift
/// TEST: Set to false to test if JSON-defined source works.
var requiresProgrammaticSource: Bool { false }
```

To:
```swift
/// JSON-defined source works correctly with proper font configuration.
var requiresProgrammaticSource: Bool { false }
```

**Step 2: Remove TEST comment from layersJSON**

Change line 39 from:
```swift
contourLabelLayer(), // TEST: Adding back to see if it breaks things
```

To:
```swift
contourLabelLayer(),
```

**Step 3: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 4: Commit**

```bash
git add MapOutClone/Domain/Services/Overlays/ContourOverlay.swift
git commit -m "$(cat <<'EOF'
chore: remove TEST comments from ContourOverlay

The JSON-based contour source and label layer work correctly when using
fonts available in the style's glyph resources (Noto Sans Regular).
EOF
)"
```

---

## Task 3: Remove Deprecated applyAfterLoad from ContourOverlay

**Files:**
- Modify: `MapOutClone/Domain/Services/Overlays/ContourOverlay.swift:116-217`

**Step 1: Delete the deprecated extension**

Remove lines 116-217 (the entire `// MARK: - Programmatic Source/Layer Application (DEPRECATED)` section including the swiftlint disable comments and the `#if !UNIT_TESTS` extension block).

The file should end after line 114 (the closing brace of `contourLabelLayer()`).

**Step 2: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 3: Build to verify no compile errors**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`
Expected: Build succeeds (if it fails, Task 4 must be done first)

**Step 4: Commit**

```bash
git add MapOutClone/Domain/Services/Overlays/ContourOverlay.swift
git commit -m "$(cat <<'EOF'
refactor: remove deprecated programmatic ContourOverlay.applyAfterLoad

The JSON approach works correctly with proper font configuration.
The programmatic fallback (~100 lines) is no longer needed.
EOF
)"
```

---

## Task 4: Remove Dead ContourOverlay Code Path from MapLayerConfigurator

**Files:**
- Modify: `MapOutClone/Utilities/MapLayerConfigurator.swift:29-32`

**Step 1: Remove the ContourOverlay branch**

Change lines 25-33 from:
```swift
for overlay in overlays where configuration.isEnabled(overlay) {
    if let hillshade = overlay as? HillshadeOverlay {
        AppLogger.map.debug("Applying HillshadeOverlay")
        hillshade.applyAfterLoad(to: style)
    } else if let contour = overlay as? ContourOverlay {
        AppLogger.map.debug("Applying ContourOverlay programmatically")
        contour.applyAfterLoad(to: style)
    }
}
```

To:
```swift
for overlay in overlays where configuration.isEnabled(overlay) {
    if let hillshade = overlay as? HillshadeOverlay {
        AppLogger.map.debug("Applying HillshadeOverlay")
        hillshade.applyAfterLoad(to: style)
    }
}
```

**Step 2: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 3: Build to verify**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add MapOutClone/Utilities/MapLayerConfigurator.swift
git commit -m "$(cat <<'EOF'
refactor: remove dead ContourOverlay code path from MapLayerConfigurator

ContourOverlay.requiresProgrammaticSource returns false, so this branch
was unreachable. ContourOverlay is now JSON-only (no programmatic fallback).
EOF
)"
```

---

## Task 5: Reduce Verbose Diagnostic Logging in verifyContourLayers

**Files:**
- Modify: `MapOutClone/Utilities/MapLayerConfigurator.swift:57-96`

**Step 1: Replace verbose logging with concise summary**

Replace the entire `verifyContourLayers` method body (lines 57-97) with:

```swift
/// Verifies contour layers exist in the style.
/// Contour layers are defined in the style JSON, not added programmatically.
/// - Parameter style: The map style to verify.
static func verifyContourLayers(in style: MLNStyle) {
    let sourceExists = style.source(withIdentifier: SourceID.contours.identifier) != nil
    let layerCount = [LayerID.contour, LayerID.contourIndex, LayerID.contourLabel]
        .filter { style.layer(withIdentifier: $0.identifier) != nil }
        .count

    if sourceExists && layerCount == 3 {
        AppLogger.map.debug("Contour layers verified: source and 3 layers present")
    } else {
        AppLogger.map.error(
            "Contour layers incomplete: source=\(sourceExists), layers=\(layerCount)/3"
        )
    }
}
```

**Step 2: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 3: Commit**

```bash
git add MapOutClone/Utilities/MapLayerConfigurator.swift
git commit -m "$(cat <<'EOF'
refactor: simplify verifyContourLayers diagnostic logging

Replace 40 lines of verbose diagnostic output with concise summary.
Error logging retained for missing source/layers case.
EOF
)"
```

---

## Task 6: Add HillshadeOverlay to OverlayRegistry

**Files:**
- Modify: `MapOutClone/Domain/Services/OverlayRegistry.swift:13-17`

**Step 1: Include HillshadeOverlay in allOverlays**

Change lines 13-17 from:
```swift
static func allOverlays(contourProvider: ContourTileProviding) -> [StyleOverlay] {
    [
        ContourOverlay(provider: contourProvider),
    ]
}
```

To:
```swift
static func allOverlays(contourProvider: ContourTileProviding) -> [StyleOverlay] {
    [
        ContourOverlay(provider: contourProvider),
        HillshadeOverlay(),
    ]
}
```

**Step 2: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 3: Commit**

```bash
git add MapOutClone/Domain/Services/OverlayRegistry.swift
git commit -m "$(cat <<'EOF'
refactor: add HillshadeOverlay to OverlayRegistry

All overlays should be managed through the registry for consistency.
HillshadeOverlay returns requiresProgrammaticSource=true, so it will
be applied via MapLayerConfigurator.applyPostLoadModifications.
EOF
)"
```

---

## Task 7: Remove Manual HillshadeOverlay Application from MapView

**Files:**
- Modify: `MapOutClone/MapView.swift:170-171`

**Step 1: Remove manual hillshade application**

Change lines 166-175 from:
```swift
// Add bundled MBTiles source and layers for zoom 0-6
// (not included in style JSON to avoid mbtiles:// URL issues during downloads)
MapLayerConfigurator.addBundledMBTilesLayers(to: style)

// Apply hillshade overlay (programmatic - requires MLNRasterDEMSource)
HillshadeOverlay().applyAfterLoad(to: style)

// Contours are applied via JSON (no programmatic override needed)

MapLayerConfigurator.verifyContourLayers(in: style)
```

To:
```swift
// Add bundled MBTiles source and layers for zoom 0-6
// (not included in style JSON to avoid mbtiles:// URL issues during downloads)
MapLayerConfigurator.addBundledMBTilesLayers(to: style)

// Apply programmatic overlays (hillshade requires MLNRasterDEMSource)
let configuration = MapLayerConfiguration()
MapLayerConfigurator.applyPostLoadModifications(
    to: style,
    configuration: configuration,
    contourProvider: DIContainer.shared.contourProvider
)

MapLayerConfigurator.verifyContourLayers(in: style)
```

**Step 2: Run integration tests to verify hillshade still works**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 3: Commit**

```bash
git add MapOutClone/MapView.swift
git commit -m "$(cat <<'EOF'
refactor: use OverlayRegistry for hillshade instead of manual application

All programmatic overlays are now applied consistently via
MapLayerConfigurator.applyPostLoadModifications using OverlayRegistry.
EOF
)"
```

---

## Task 8: Move ContourURLClassifier to Production Code

**Files:**
- Create: `MapOutClone/Utilities/ContourURLClassifier.swift`
- Modify: `MapOutCloneUnitTests/ContourURLClassificationTests.swift`

**Step 1: Create the production file**

Create `MapOutClone/Utilities/ContourURLClassifier.swift`:

```swift
import Foundation

/// Classifies URLs for network blocking decisions.
///
/// Extracts URL classification logic from OfflineNetworkBlocker
/// for testability and reuse.
enum ContourURLClassifier {
    /// URL classification result.
    enum Classification: Equatable {
        /// TileJSON metadata URL - should always be allowed (needed for source discovery)
        case tileJSON
        /// Contour tile URL (.pbf containing "contours") - subject to blocking
        case contourTile
        /// Regular tile URL (.pbf, /planet/, etc.) - subject to blocking
        case regularTile
        /// Resource URL (styles, fonts, sprites, glyphs) - always allowed
        case resource
        /// Other URL - allowed by default
        case other
    }

    /// Classifies a URL for network blocking decisions.
    ///
    /// - Parameter urlString: The URL to classify.
    /// - Returns: The classification determining how the URL should be handled.
    static func classify(_ urlString: String) -> Classification {
        // Resources are always allowed
        if urlString.contains("/styles/") ||
            urlString.contains("/sprites/") ||
            urlString.contains("/fonts/") ||
            urlString.contains("/glyphs/")
        {
            return .resource
        }

        // TileJSON is metadata, not a tile - must be allowed for source discovery
        if urlString.contains("tiles.json") {
            return .tileJSON
        }

        // Check if it's a contour-related URL
        let isContourRelated = urlString.contains("contours") || urlString.contains("contour")

        // Check if it's an actual tile request
        let isTileRequest = urlString.contains(".pbf") ||
            urlString.contains("/planet/") ||
            urlString.contains("/{z}/{x}/{y}")

        if isContourRelated && isTileRequest {
            return .contourTile
        }

        if isTileRequest {
            return .regularTile
        }

        return .other
    }
}
```

**Step 2: Remove duplicate from test file**

In `MapOutCloneUnitTests/ContourURLClassificationTests.swift`, delete lines 135-194 (the `// MARK: - URL Classifier` section and the `ContourURLClassifier` enum definition).

**Step 3: Add the new file to Xcode project**

Note: The file needs to be added to the Xcode project. This may require manual action or using `xcodegen` if the project uses it.

**Step 4: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 5: Commit**

```bash
git add MapOutClone/Utilities/ContourURLClassifier.swift MapOutCloneUnitTests/ContourURLClassificationTests.swift
git commit -m "$(cat <<'EOF'
refactor: move ContourURLClassifier to production code

The URL classification logic was defined in a test file but is useful
for production code (OfflineNetworkBlocker). Now properly extracted.
EOF
)"
```

---

## Task 9: Delete Worthless Tests

**Files:**
- Modify: `MapOutCloneTests/ExactAppFlowContourTests.swift`
- Modify: `MapOutCloneUnitTests/ContourDownloadTests.swift`

**Step 1: Delete screenshot test from ExactAppFlowContourTests**

Delete the entire `screenshotMapAtGrenoble` test (lines 606-663) - it always passes and is purely for visual inspection.

**Step 2: Delete documentation test from ContourDownloadTests**

Delete the entire `documentsNetworkBlockerBehavior` test (lines 100-119) - it's documentation disguised as a test.

**Step 3: Delete diagnostic test that uses Issue.record**

Delete the entire `diagnosticNthLineValues` test from ExactAppFlowContourTests (lines 508-603) - it abuses Issue.record for diagnostic output.

**Step 4: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 5: Commit**

```bash
git add MapOutCloneTests/ExactAppFlowContourTests.swift MapOutCloneUnitTests/ContourDownloadTests.swift
git commit -m "$(cat <<'EOF'
test: remove worthless tests

Deleted:
- screenshotMapAtGrenoble: always passes, visual inspection only
- diagnosticNthLineValues: abuses Issue.record for diagnostic output
- documentsNetworkBlockerBehavior: documentation, not a test
EOF
)"
```

---

## Task 10: Final Verification

**Step 1: Run all unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 2: Run integration tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test`
Expected: All tests pass

**Step 3: Build the app**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`
Expected: Build succeeds with no warnings related to our changes

**Step 4: Review changes**

Run: `git diff HEAD~10..HEAD --stat`
Verify: Changes align with plan objectives

---

## Summary of Changes

| Task | Type | Description |
|------|------|-------------|
| 1 | Critical Fix | Restore `_isBlockingEnabled` default to `true` |
| 2 | Cleanup | Remove TEST comments from ContourOverlay |
| 3 | Dead Code | Remove deprecated `applyAfterLoad` (~100 lines) |
| 4 | Dead Code | Remove unreachable ContourOverlay branch |
| 5 | Cleanup | Simplify verbose diagnostic logging |
| 6 | Architecture | Add HillshadeOverlay to OverlayRegistry |
| 7 | Architecture | Use registry pattern for hillshade in MapView |
| 8 | Refactor | Move ContourURLClassifier to production |
| 9 | Test Quality | Delete worthless tests |
| 10 | Verification | Final test and build verification |

**Estimated reduction:** ~200 lines of dead/debugging code removed
