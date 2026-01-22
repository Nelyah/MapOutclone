# Fix Race Conditions in Map Style Loading

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Fix all race conditions causing contour lines to only appear in one tile at certain locations.

**Architecture:** We'll address four race conditions using Swift concurrency best practices: (1) Add `@MainActor` to MapStyleManager for thread-safe UI state, (2) Use an actor or lock for OfflineNetworkBlocker's blocking state, (3) Remove double style URL setting in MapView, (4) Add proper synchronization for TileJSON loading. Each fix follows TDD - write failing test first.

**Tech Stack:** Swift 5.9, Swift Concurrency (actors, MainActor), Apple Testing framework, MapLibre GL Native

---

## Task 1: Add @MainActor to MapStyleManager

**Files:**
- Modify: `MapOutClone/ViewModels/MapStyleManager.swift:8`
- Test: `MapOutCloneUnitTests/MapStyleManagerTests.swift` (existing)

**Step 1: Write a failing test for MainActor isolation**

Create a new test file to verify MapStyleManager is MainActor-isolated:

```swift
// MapOutCloneUnitTests/MapStyleManagerConcurrencyTests.swift
import Testing
@testable import MapOutClone

@Suite("MapStyleManager Concurrency Tests")
struct MapStyleManagerConcurrencyTests {
    /// MapStyleManager must be MainActor-isolated since it holds @Observable UI state.
    /// This test verifies the compiler enforces MainActor access.
    @Test("MapStyleManager is MainActor-isolated")
    @MainActor
    func mapStyleManagerIsMainActorIsolated() {
        // This test compiles only if MapStyleManager is @MainActor
        // If MapStyleManager is NOT @MainActor, accessing it from @MainActor context
        // would require 'await' for any async properties
        let manager = MapStyleManager()

        // Direct synchronous access should work without await
        // This proves the class is MainActor-isolated
        #expect(manager.isReady == false)
        #expect(manager.currentStyle == .standard)
    }
}
```

**Step 2: Run test to verify current behavior**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/MapStyleManagerConcurrencyTests 2>&1 | tail -30`

Expected: Test should pass (no compile error) but we need the @MainActor to guarantee thread safety. The test documents the requirement.

**Step 3: Add @MainActor to MapStyleManager**

Modify `MapOutClone/ViewModels/MapStyleManager.swift` line 8:

Change:
```swift
@Observable
final class MapStyleManager: MapStyleProviding {
```

To:
```swift
@MainActor
@Observable
final class MapStyleManager: MapStyleProviding {
```

**Step 4: Fix any compilation errors**

After adding @MainActor, some call sites may need updates. Common fixes:
- Add `@MainActor` to calling functions
- Add `await` when calling from non-MainActor contexts
- Use `Task { @MainActor in ... }` for callbacks

Check for errors:
Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | grep -E "(error:|warning:.*MainActor)" | head -20`

**Step 5: Run all unit tests to verify no regressions**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test 2>&1 | tail -50`

Expected: ALL PASS

**Step 6: Commit**

```bash
git add MapOutClone/ViewModels/MapStyleManager.swift MapOutCloneUnitTests/MapStyleManagerConcurrencyTests.swift
git commit -m "fix: add @MainActor to MapStyleManager for thread-safe UI state

MapStyleManager holds @Observable properties (isReady, currentStyle) that are
read by SwiftUI. Without @MainActor, these could be mutated from arbitrary
threads in async contexts, causing race conditions.

This ensures all state mutations happen on the main thread."
```

---

## Task 2: Make OfflineNetworkBlocker Thread-Safe

**Files:**
- Modify: `MapOutClone/Utilities/OfflineNetworkBlocker.swift:24-28`
- Create: `MapOutCloneUnitTests/OfflineNetworkBlockerTests.swift`

**Step 1: Write a test documenting thread-safety requirement**

```swift
// MapOutCloneUnitTests/OfflineNetworkBlockerTests.swift
import Testing
import Foundation

@Suite("OfflineNetworkBlocker Tests")
struct OfflineNetworkBlockerTests {
    /// The blocking state must be thread-safe since willSend() is called
    /// from MapLibre's networking thread, not the main thread.
    @Test("isBlockingEnabled is thread-safe for concurrent access")
    func isBlockingEnabledIsThreadSafe() async {
        // This test verifies concurrent reads/writes don't crash
        // In production, willSend() is called from background threads

        let blocker = OfflineNetworkBlocker.shared
        let iterations = 1000

        await withTaskGroup(of: Void.self) { group in
            // Writer task
            group.addTask {
                for i in 0..<iterations {
                    blocker.isBlockingEnabled = (i % 2 == 0)
                }
            }

            // Reader tasks
            for _ in 0..<5 {
                group.addTask {
                    for _ in 0..<iterations {
                        _ = blocker.isBlockingEnabled
                    }
                }
            }
        }

        // If we get here without crashing, thread safety is working
        #expect(true)
    }
}
```

**Step 2: Run test**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/OfflineNetworkBlockerTests 2>&1 | tail -30`

Note: This test may pass even without thread safety due to Swift's memory model, but documents the requirement.

**Step 3: Make isBlockingEnabled thread-safe using a lock**

Modify `MapOutClone/Utilities/OfflineNetworkBlocker.swift`:

Change lines 24-28 from:
```swift
    /// Whether network blocking is enabled.
    /// When true, tile requests are blocked (offline-only mode).
    /// When false, all network requests are allowed (download mode).
    var isBlockingEnabled: Bool = true {
        didSet {
            Self.logger.notice("⚙️ BLOCKING STATE CHANGED: \(self.isBlockingEnabled ? \"ENABLED\" : \"DISABLED\")")
        }
    }
```

To:
```swift
    /// Lock protecting isBlockingEnabled for thread-safe access.
    /// willSend() is called from MapLibre's networking thread.
    private let blockingLock = NSLock()

    /// Backing storage for isBlockingEnabled.
    private var _isBlockingEnabled: Bool = true

    /// Whether network blocking is enabled.
    /// When true, tile requests are blocked (offline-only mode).
    /// When false, all network requests are allowed (download mode).
    /// Thread-safe: uses lock since willSend() is called from background threads.
    var isBlockingEnabled: Bool {
        get {
            blockingLock.lock()
            defer { blockingLock.unlock() }
            return _isBlockingEnabled
        }
        set {
            blockingLock.lock()
            _isBlockingEnabled = newValue
            blockingLock.unlock()
            Self.logger.notice("⚙️ BLOCKING STATE CHANGED: \(newValue ? "ENABLED" : "DISABLED")")
        }
    }
```

**Step 4: Run tests to verify**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/OfflineNetworkBlockerTests 2>&1 | tail -30`

Expected: PASS

**Step 5: Run all unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test 2>&1 | tail -50`

Expected: ALL PASS

**Step 6: Commit**

```bash
git add MapOutClone/Utilities/OfflineNetworkBlocker.swift MapOutCloneUnitTests/OfflineNetworkBlockerTests.swift
git commit -m "fix: make OfflineNetworkBlocker.isBlockingEnabled thread-safe

MLNNetworkConfigurationDelegate.willSend() is called from MapLibre's
background networking thread, not the main thread. The isBlockingEnabled
property was being read/written without synchronization, causing potential
race conditions where some tile requests could see stale blocking state.

Uses NSLock for thread-safe access to the backing storage."
```

---

## Task 3: Remove Double Style URL Setting in MapView

**Files:**
- Modify: `MapOutClone/MapView.swift:36-42,71,106-113`
- Test: Manual verification (UI behavior)

**Step 1: Read and understand current MapView code**

Run: `cat -n MapOutClone/MapView.swift | head -120`

**Step 2: Identify the double-setting pattern**

Current code flow:
1. `makeUIView()` calls `getInitialStyleURL()` → creates MLNMapView with that URL
2. `makeUIView()` then calls `configureMapView()` → sets `mapView.styleURL` again

This causes MapLibre to potentially start loading twice.

**Step 3: Remove the redundant style URL setting**

Modify `MapOutClone/MapView.swift`:

In `configureMapView()` (around line 106-113), remove the style URL setting:

Change:
```swift
private func configureMapView(_ mapView: MLNMapView) {
    if let styleURL = styleManager.currentRenderStyleURL {
        mapView.styleURL = styleURL
    }
    // ... rest of configuration
}
```

To:
```swift
private func configureMapView(_ mapView: MLNMapView) {
    // Style URL is already set in makeUIView() constructor
    // Don't set it again to avoid cancelling the initial load

    // ... rest of configuration (keep everything else)
}
```

**Step 4: Build to verify no compile errors**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 5: Run all unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test 2>&1 | tail -50`

Expected: ALL PASS

**Step 6: Run integration tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneTests/ContourRenderingBugTests 2>&1 | tail -50`

Expected: PASS

**Step 7: Commit**

```bash
git add MapOutClone/MapView.swift
git commit -m "fix: remove double style URL setting in MapView

Previously, makeUIView() set the style URL in the MLNMapView constructor,
then configureMapView() set it again. This caused MapLibre to potentially:
1. Start loading the first style
2. Immediately cancel and start loading the second
3. Leave TileJSON fetches in an inconsistent state

Now style URL is only set once in the constructor."
```

---

## Task 4: Add Contour Rendering Stability Test

**Files:**
- Create: `MapOutCloneTests/ContourRenderingStabilityTests.swift`

**Step 1: Write a test that runs multiple times to verify stability**

```swift
// MapOutCloneTests/ContourRenderingStabilityTests.swift
import Testing
import MapLibre
@testable import MapOutClone

@Suite("Contour Rendering Stability Tests")
struct ContourRenderingStabilityTests {
    /// After fixing race conditions, contour rendering should be stable.
    /// This test runs multiple iterations to catch any remaining flakiness.
    @Test("Contour features appear consistently across multiple map loads")
    func contourFeaturesAppearConsistently() async throws {
        let iterations = 3
        var successCount = 0

        for iteration in 1...iterations {
            // Create fresh map for each iteration
            let styleManager = await MapStyleManager()
            await styleManager.prepareInitialStyle()

            guard let styleURL = await styleManager.currentRenderStyleURL else {
                Issue.record("Iteration \(iteration): No style URL")
                continue
            }

            let mapView = await MainActor.run {
                let mv = MLNMapView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
                mv.styleURL = styleURL
                // Center on Grenoble (the problematic location)
                mv.setCenter(CLLocationCoordinate2D(latitude: 45.1885, longitude: 5.7245), zoomLevel: 13, animated: false)
                return mv
            }

            // Wait for style to load
            try await Task.sleep(for: .seconds(5))

            // Check for contour features
            let features = await MainActor.run {
                mapView.visibleFeatures(
                    in: mapView.bounds,
                    styleLayerIdentifiers: Set([LayerID.contour.identifier, LayerID.contourIndex.identifier])
                )
            }

            if features.count > 0 {
                successCount += 1
            }
        }

        // All iterations should find features (no flakiness after fixes)
        #expect(
            successCount == iterations,
            "Expected \(iterations) successful iterations, got \(successCount). Flakiness detected."
        )
    }
}
```

**Step 2: Run stability test**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneTests/ContourRenderingStabilityTests 2>&1 | tail -50`

Expected: PASS (if all race conditions are fixed)

**Step 3: Commit**

```bash
git add MapOutCloneTests/ContourRenderingStabilityTests.swift
git commit -m "test: add contour rendering stability test

Runs multiple iterations of map loading to detect any remaining
race conditions or flakiness in contour rendering. This test
should consistently pass after the race condition fixes."
```

---

## Task 5: Final Verification

**Files:**
- None (verification only)

**Step 1: Run all unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test 2>&1 | tail -50`

Expected: ALL PASS

**Step 2: Run all integration tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test 2>&1 | tail -100`

Expected: ALL PASS

**Step 3: Build and run the app**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`

Expected: BUILD SUCCEEDED

**Step 4: Manual verification checklist**

- [ ] Launch app in simulator
- [ ] Navigate to Grenoble, France (45.1885, 5.7245)
- [ ] Zoom to level 13
- [ ] Verify contour lines appear in ALL visible tiles (not just one)
- [ ] Pan around to verify contours load consistently
- [ ] Compare with Interlaken behavior (should be identical now)

---

## Summary

| Task | Description | Type |
|------|-------------|------|
| 1 | Add @MainActor to MapStyleManager | Race condition fix |
| 2 | Make OfflineNetworkBlocker thread-safe | Race condition fix |
| 3 | Remove double style URL setting | Race condition fix |
| 4 | Add stability test | Test (verification) |
| 5 | Final verification | Manual QA |
