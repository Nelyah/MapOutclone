# Test Speedup Handoff

## Goal
Reduce test runtime by avoiding simulator/app launch for tests that do not need it.

## Current State
- All tests live in the `MapOutCloneTests` iOS test target.
- This target is **app-hosted** (has `TEST_HOST`/`BUNDLE_LOADER`), which forces simulator startup.
- Roughly **16/22 test files (~73%)** are pure logic and could run hostless if moved.

## Host-Required Tests (Keep App-Hosted)
These rely on SwiftUI/MapLibre and require iOS runtime:
- `MapOutCloneTests/MapViewTests.swift`
- `MapOutCloneTests/DownloadCompletionIntegrationTests.swift`
- `MapOutCloneTests/MapDownloadViewTests.swift`
- `MapOutCloneTests/GridDownloadViewTests.swift`
- `MapOutCloneTests/DownloadPromptViewTests.swift`
- `MapOutCloneTests/OfflineRegionsListViewTests.swift`

## Hostless Candidates (Move)
Everything else in `MapOutCloneTests` is pure logic and can be hostless:
- `CoordinateBoundsTests.swift`
- `DownloadCompletionBugTests.swift`
- `GrayscaleOverlayServiceTests.swift`
- `GridCellProviderTests.swift`
- `GridCellTests.swift`
- `GridOverlayRendererTests.swift`
- `GridSelectionHierarchyTests.swift`
- `GridSelectionManagerTests.swift`
- `MapStyleManagerTests.swift`
- `MapStyleTests.swift`
- `OfflineManagerTests.swift`
- `OfflineRegionTests.swift`
- `OfflineRegionTests.swift`
- `OfflineRegionsListViewTests.swift` (NOTE: keep hosted; SwiftUI)
- `SizeEstimationBugTests.swift`
- `SizeEstimationDisplayBugTests.swift`
- `TileSizeEstimatorTests.swift`
- `ZoomUnlockBugTests.swift`

## Recommended Approach (Professional Pattern)
### Option A (Best): Swift Package for Core Logic
1) Create a new Swift package (e.g., `MapOutCore` or `MapOutDomain`).
2) Move non-UI logic from `MapOutClone` into the package.
3) Move the hostless test files into the package’s test target.
4) Run with `swift test` for fast feedback.

### Option B (Faster Setup): Hostless XCTest Target in Xcode
1) Add a new test target (non-hosted) that links only Foundation.
2) Move logic-only tests there.
3) Keep view/MapLibre tests in `MapOutCloneTests`.

## Useful References in Project
- App-hosted config lives in `MapOutClone.xcodeproj/project.pbxproj` under `MapOutCloneTests` with:
  - `TEST_HOST = "$(BUILT_PRODUCTS_DIR)/MapOutClone.app/..."`
  - `BUNDLE_LOADER = "$(TEST_HOST)"`

## Next Steps
1) Decide between Swift Package vs hostless test target.
2) If Swift Package: identify core logic modules and move files (models, services, managers).
3) Update imports in tests and app code.
4) Keep a small integration suite in the hosted target.

## Expected Outcome
- Majority of tests run without simulator.
- Faster local iteration and CI.
- Simulator used only for integration/UI tests.
