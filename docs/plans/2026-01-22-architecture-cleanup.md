# Architecture Cleanup Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Fix 7 validated architecture smells to improve code quality, testability, and maintainability.

**Architecture:** Address layer violations, missing protocols, code duplication, and create centralized logging. Each fix is isolated and can be deployed independently.

**Tech Stack:** Swift, SwiftUI, MapLibre, Apple Testing framework

---

## Task 1: Fix OfflineRegionsListView Deletion Loop

**Files:**
- Modify: `MapOutClone/Views/OfflineRegionsListView.swift:189-200`

**Step 1: Read current implementation**

Read `MapOutClone/Views/OfflineRegionsListView.swift` to find the `deleteAllRegions()` method.

**Step 2: Verify OfflineManager has deleteAllRegions()**

Read `MapOutClone/ViewModels/OfflineManager.swift` to confirm `deleteAllRegions()` exists and handles error logging.

**Step 3: Replace reimplemented loop with manager call**

Replace:
```swift
private func deleteAllRegions() async {
    isDeletingAll = true
    let regionsToDelete = offlineManager.regions
    for region in regionsToDelete {
        do {
            try await offlineManager.deleteRegion(region)
        } catch {
            AppLogger.offline.error("Failed to delete region \(region.name): \(error.localizedDescription)")
        }
    }
    isDeletingAll = false
}
```

With:
```swift
private func deleteAllRegions() async {
    isDeletingAll = true
    do {
        try await offlineManager.deleteAllRegions()
    } catch {
        AppLogger.offline.error("Failed to delete all regions: \(error.localizedDescription)")
    }
    isDeletingAll = false
}
```

**Step 4: Build to verify compilation**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`

**Step 5: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`

**Step 6: Commit**

```bash
git add MapOutClone/Views/OfflineRegionsListView.swift
git commit -m "refactor: delegate deleteAllRegions to OfflineManager"
```

---

## Task 2: Add applyAfterLoad to StyleOverlay Protocol

**Files:**
- Modify: `MapOutClone/Domain/Protocols/StyleOverlay.swift`
- Modify: `MapOutClone/Domain/Services/Overlays/ContourOverlay.swift`
- Modify: `MapOutClone/Utilities/MapLayerConfigurator.swift`

**Step 1: Read current StyleOverlay protocol**

Read `MapOutClone/Domain/Protocols/StyleOverlay.swift` to understand current interface.

**Step 2: Add applyAfterLoad method with default empty implementation**

Add to protocol:
```swift
#if !UNIT_TESTS
/// Applies programmatic modifications after style loads.
/// Default implementation does nothing.
func applyAfterLoad(to style: MLNStyle)
#endif
```

Add default extension:
```swift
#if !UNIT_TESTS
extension StyleOverlay {
    func applyAfterLoad(to style: MLNStyle) {
        // Default: no programmatic modifications needed
    }
}
#endif
```

**Step 3: Verify HillshadeOverlay already implements applyAfterLoad**

Read `MapOutClone/Domain/Services/Overlays/HillshadeOverlay.swift` to confirm it has `applyAfterLoad(to:)`.

**Step 4: Verify ContourOverlay compiles with default implementation**

`ContourOverlay` should compile without changes since it uses the default empty implementation.

**Step 5: Update MapLayerConfigurator to use polymorphism**

Replace in `MapOutClone/Utilities/MapLayerConfigurator.swift`:
```swift
for overlay in overlays where configuration.isEnabled(overlay) {
    if let hillshade = overlay as? HillshadeOverlay {
        AppLogger.map.debug("Applying HillshadeOverlay")
        hillshade.applyAfterLoad(to: style)
    }
}
```

With:
```swift
for overlay in overlays where configuration.isEnabled(overlay) {
    if overlay.requiresProgrammaticSource {
        AppLogger.map.debug("Applying \(overlay.overlayID) programmatic modifications")
        overlay.applyAfterLoad(to: style)
    }
}
```

**Step 6: Build to verify compilation**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`

**Step 7: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`

**Step 8: Commit**

```bash
git add MapOutClone/Domain/Protocols/StyleOverlay.swift MapOutClone/Utilities/MapLayerConfigurator.swift
git commit -m "refactor: add applyAfterLoad to StyleOverlay protocol"
```

---

## Task 3: Move DefaultStyleFileManager to Data Layer

**Files:**
- Move: `MapOutClone/Domain/Services/StyleFileManager.swift` → `MapOutClone/Data/Services/StyleFileManager.swift`
- Verify: Protocol stays at `MapOutClone/Domain/Protocols/StyleFileManaging.swift`

**Step 1: Verify protocol location is correct**

Read `MapOutClone/Domain/Protocols/StyleFileManaging.swift` - this should stay in Domain.

**Step 2: Create Data/Services directory if needed**

Check if `MapOutClone/Data/Services/` exists. If not, it will be created when moving the file.

**Step 3: Move implementation file**

```bash
mkdir -p MapOutClone/Data/Services
git mv MapOutClone/Domain/Services/StyleFileManager.swift MapOutClone/Data/Services/StyleFileManager.swift
```

**Step 4: Update Xcode project file references**

Open Xcode and move file in project navigator, or update `.pbxproj` manually.

**Step 5: Build to verify compilation**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`

**Step 6: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`

**Step 7: Commit**

```bash
git add -A
git commit -m "refactor: move DefaultStyleFileManager to Data layer"
```

---

## Task 4: Create Centralized Logging System

**Files:**
- Create: `MapOutClone/Utilities/Logging/DebugFileLogger.swift`
- Modify: `MapOutClone/ViewModels/OfflineManager.swift`
- Modify: `MapOutClone/Utilities/OfflineNetworkBlocker.swift`

**Step 1: Write test for DebugFileLogger**

Create `MapOutCloneUnitTests/DebugFileLoggerTests.swift`:
```swift
import Testing
import Foundation

@Suite("DebugFileLogger Tests")
struct DebugFileLoggerTests {
    @Test("writes timestamped message to file")
    func writesTimestampedMessage() throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-debug-\(UUID().uuidString).log")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let logger = DebugFileLogger(fileURL: tempURL)
        logger.log("Test message")

        let contents = try String(contentsOf: tempURL, encoding: .utf8)
        #expect(contents.contains("Test message"))
        #expect(contents.contains("["))  // Has timestamp brackets
    }

    @Test("appends multiple messages")
    func appendsMultipleMessages() throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-debug-\(UUID().uuidString).log")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let logger = DebugFileLogger(fileURL: tempURL)
        logger.log("First")
        logger.log("Second")

        let contents = try String(contentsOf: tempURL, encoding: .utf8)
        #expect(contents.contains("First"))
        #expect(contents.contains("Second"))
    }
}
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/DebugFileLoggerTests`

Expected: FAIL - DebugFileLogger not found

**Step 3: Create DebugFileLogger implementation**

Create `MapOutClone/Utilities/Logging/DebugFileLogger.swift`:
```swift
import Foundation

/// Writes timestamped debug messages to a file.
/// Thread-safe for concurrent logging.
final class DebugFileLogger: Sendable {
    /// The file URL where logs are written.
    let fileURL: URL

    private let queue = DispatchQueue(label: "com.mapoutclone.debuglogger")

    /// Creates a logger that writes to the specified file.
    /// - Parameter fileURL: The file URL to write logs to.
    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// Logs a timestamped message to the file.
    /// - Parameter message: The message to log.
    func log(_ message: String) {
        queue.async { [fileURL] in
            let timestamp = ISO8601DateFormatter().string(from: Date())
            let line = "[\(timestamp)] \(message)\n"
            guard let data = line.data(using: .utf8) else { return }

            if FileManager.default.fileExists(atPath: fileURL.path) {
                if let handle = try? FileHandle(forWritingTo: fileURL) {
                    handle.seekToEndOfFile()
                    handle.write(data)
                    try? handle.close()
                }
            } else {
                try? data.write(to: fileURL)
            }
        }
    }
}
```

**Step 4: Add file to Xcode project**

Add `DebugFileLogger.swift` to the MapOutClone target and `DebugFileLoggerTests.swift` to MapOutCloneUnitTests target.

**Step 5: Run test to verify it passes**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneUnitTests/DebugFileLoggerTests`

Expected: PASS

**Step 6: Commit logger implementation**

```bash
git add MapOutClone/Utilities/Logging/DebugFileLogger.swift MapOutCloneUnitTests/DebugFileLoggerTests.swift
git commit -m "feat: add centralized DebugFileLogger utility"
```

**Step 7: Update OfflineManager to use DebugFileLogger**

Replace in `MapOutClone/ViewModels/OfflineManager.swift`:
```swift
private static let debugLogURL = FileManager.default.temporaryDirectory
    .appendingPathComponent("offline-manager-debug.log")

private static func logDebug(_ message: String) {
    let timestamp = ISO8601DateFormatter().string(from: Date())
    let line = "[\(timestamp)] \(message)\n"
    if let data = line.data(using: .utf8) {
        if FileManager.default.fileExists(atPath: debugLogURL.path) {
            if let handle = try? FileHandle(forWritingTo: debugLogURL) {
                handle.seekToEndOfFile()
                handle.write(data)
                handle.closeFile()
            }
        } else {
            try? data.write(to: debugLogURL)
        }
    }
}
```

With:
```swift
private static let debugLogger = DebugFileLogger(
    fileURL: FileManager.default.temporaryDirectory
        .appendingPathComponent("offline-manager-debug.log")
)

private static func logDebug(_ message: String) {
    debugLogger.log(message)
}
```

**Step 8: Update OfflineNetworkBlocker to use DebugFileLogger**

Replace similar code in `MapOutClone/Utilities/OfflineNetworkBlocker.swift`:
```swift
private static let debugLogger = DebugFileLogger(
    fileURL: FileManager.default.temporaryDirectory
        .appendingPathComponent("network-blocker-debug.log")
)

private static func logDebug(_ message: String) {
    debugLogger.log(message)
}
```

**Step 9: Build and run all tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`

**Step 10: Commit refactoring**

```bash
git add MapOutClone/ViewModels/OfflineManager.swift MapOutClone/Utilities/OfflineNetworkBlocker.swift
git commit -m "refactor: use centralized DebugFileLogger"
```

---

## Task 5: Expand MapStyleProviding Protocol

**Files:**
- Modify: `MapOutClone/Domain/Protocols/MapStyleProviding.swift`
- Verify: `MapOutClone/ViewModels/MapStyleManager.swift` already conforms

**Step 1: Read current protocol**

Read `MapOutClone/Domain/Protocols/MapStyleProviding.swift`.

**Step 2: Read MapStyleManager public methods**

Read `MapOutClone/ViewModels/MapStyleManager.swift` to identify URL methods that should be in protocol.

**Step 3: Add URL methods to protocol**

Add to `MapStyleProviding`:
```swift
/// Returns the style URL for downloading offline regions.
func downloadStyleURL(for style: MapStyle) throws -> URL

/// Returns the style URL for rendering the map.
func renderStyleURL(for style: MapStyle) throws -> URL

/// Asynchronously returns the style URL for downloading, caching if needed.
func downloadStyleURLAsync(for style: MapStyle) async throws -> URL

/// Asynchronously returns the style URL for rendering, caching if needed.
func renderStyleURLAsync(for style: MapStyle) async throws -> URL
```

**Step 4: Verify MapStyleManager conforms**

Build should succeed since `MapStyleManager` already has these methods.

**Step 5: Build to verify compilation**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`

**Step 6: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`

**Step 7: Commit**

```bash
git add MapOutClone/Domain/Protocols/MapStyleProviding.swift
git commit -m "refactor: add URL methods to MapStyleProviding protocol"
```

---

## Task 6: Standardize Post-Load Method Naming

**Files:**
- Modify: `MapOutClone/Utilities/PostLoadModifiers/MBTilesSourceModifier.swift`
- Modify: `MapOutClone/Domain/Protocols/PostLoadModifier.swift` (if exists)

**Step 1: Read PostLoadModifier protocol**

Read `MapOutClone/Domain/Protocols/PostLoadModifier.swift` or find where it's defined.

**Step 2: Read MBTilesSourceModifier**

Read `MapOutClone/Utilities/PostLoadModifiers/MBTilesSourceModifier.swift`.

**Step 3: Rename apply(to:) to applyAfterLoad(to:)**

Update the protocol and implementation to use consistent naming with `StyleOverlay.applyAfterLoad(to:)`.

**Step 4: Update all callers of apply(to:)**

Search for `modifier.apply(to:` and update to `modifier.applyAfterLoad(to:`.

**Step 5: Build to verify compilation**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`

**Step 6: Run unit tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`

**Step 7: Commit**

```bash
git add -A
git commit -m "refactor: standardize post-load method naming to applyAfterLoad"
```

---

## Task 7: Evaluate OfflineStyleLoader for Removal

**Files:**
- Analyze: `MapOutClone/Domain/Services/StyleBuilders/OfflineStyleLoader.swift`
- Search: All references to `OfflineStyleLoader`

**Step 1: Find all usages of OfflineStyleLoader**

Search codebase for `OfflineStyleLoader` to see what depends on it.

**Step 2: Document findings**

If OfflineStyleLoader is unused or can be replaced:
- List the methods that are still called
- Identify what would need to change to remove it

**Step 3: If safe to remove, delete the file**

```bash
git rm MapOutClone/Domain/Services/StyleBuilders/OfflineStyleLoader.swift
```

**Step 4: If not safe, create tech debt ticket**

Document why it can't be removed yet and what needs to happen first.

**Step 5: Build to verify compilation**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build`

**Step 6: Run all tests**

Run: `xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test`

**Step 7: Commit if removed**

```bash
git add -A
git commit -m "chore: remove dead OfflineStyleLoader code"
```

---

## Final Verification

After all tasks complete:

1. **Run full unit test suite:**
   ```bash
   xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneUnitTests -destination 'platform=iOS Simulator,name=iPhone 17' test
   ```

2. **Run integration tests:**
   ```bash
   xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test
   ```

3. **Manual verification:**
   - Launch app in simulator
   - Load map with contours enabled
   - Load map with hillshade enabled
   - Download an offline region
   - Delete all offline regions

4. **Pre-commit hooks:**
   ```bash
   lefthook run pre-commit --all-files
   ```
