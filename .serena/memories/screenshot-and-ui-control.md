# Screenshot and UI Control for MapOutClone

## Overview

This project has tools for taking screenshots and controlling the iOS simulator UI, useful for visual debugging and verifying UI changes.

## Taking Screenshots

### Simple Screenshot (Recommended)

```bash
# Take a screenshot of the current simulator state
xcrun simctl io "iPhone 17" screenshot /tmp/MapOutClone_Screenshots/my_screenshot.png
```

### Reading Screenshots in Claude

After taking a screenshot, read it with the Read tool:
```
Read tool: /tmp/MapOutClone_Screenshots/my_screenshot.png
```

Claude can view PNG images directly and analyze the UI.

## Launching the App

### Build and Install

```bash
# Build the app
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone \
  -destination 'platform=iOS Simulator,name=iPhone 17' build

# Install to simulator
xcrun simctl install "iPhone 17" \
  /Users/chloe/Library/Developer/Xcode/DerivedData/MapOutClone-fybsdvtwklyysachidlxzuytqekd/Build/Products/Debug-iphonesimulator/MapOutClone.app
```

### Launch the App

```bash
# IMPORTANT: Use the correct bundle ID
xcrun simctl launch "iPhone 17" com.nelyah.MapOutClone

# To terminate first (if already running)
xcrun simctl terminate "iPhone 17" com.nelyah.MapOutClone
```

**Note:** The bundle ID is `com.nelyah.MapOutClone`, NOT `com.dequeker.MapOutClone`.

## Debugging with File Output

Since `print()` statements don't appear in simctl console, write debug info to files:

```swift
// In Swift code - write debug info to temp file
let debugPath = FileManager.default.temporaryDirectory.appendingPathComponent("debug.txt")
try? "Debug info here".write(to: debugPath, atomically: true, encoding: .utf8)
```

Then read it from the simulator's container:
```bash
# Find the debug file
find ~/Library/Developer/CoreSimulator/Devices -name "debug.txt" 2>/dev/null

# Read it
cat <path_to_file>
```

## Simulator Control

### Boot/Shutdown

```bash
# Boot simulator
xcrun simctl boot "iPhone 17"

# Open Simulator app
open -a Simulator

# Shutdown
xcrun simctl shutdown "iPhone 17"

# Shutdown all
xcrun simctl shutdown all
```

### List Available Simulators

```bash
xcrun simctl list devices available | grep -E "(iPhone|iPad)"
```

## Swift Snapshot Testing

The project uses `swift-snapshot-testing` for automated screenshot tests.

### Run Snapshot Tests

```bash
# Run all screenshot tests
xcodebuild test -project MapOutClone.xcodeproj -scheme MapOutCloneTests \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:MapOutCloneTests/ScreenshotTests
```

### Screenshot Scenarios

Scenarios are defined in `MapOutCloneTests/Snapshots/ScreenshotScenarios.swift`:

- `default_map` - Default map view
- `download_in_progress` - Shows download progress
- `grayscale_with_cutout` - Shows grayscale overlay with cutouts

### Reference Images

Stored in: `MapOutCloneTests/Snapshots/__Snapshots__/`

## Visual Debug UI Tests

Located in `MapOutCloneUITests/VisualDebugTests.swift`:

```bash
# Run visual debug tests (captures multiple screenshots)
xcodebuild test -project MapOutClone.xcodeproj -scheme MapOutCloneUITests \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

Screenshots are saved to the test results bundle.

## Workflow for Visual Bug Fixing

1. **Build and launch the app:**
   ```bash
   xcodebuild build ... && xcrun simctl install ... && xcrun simctl launch ...
   ```

2. **Wait for UI to stabilize:**
   ```bash
   sleep 8  # Wait for map tiles to load
   ```

3. **Take screenshot:**
   ```bash
   xcrun simctl io "iPhone 17" screenshot /tmp/screenshot.png
   ```

4. **View in Claude:**
   Use Read tool on the screenshot path

5. **If debugging state, add file-based logging:**
   - Add `try? debugInfo.write(to: debugPath, ...)` in Swift code
   - Rebuild, relaunch, and read the debug file

## Common Issues

### App Won't Launch
- Check bundle ID is correct: `com.nelyah.MapOutClone`
- Try terminating first: `xcrun simctl terminate ...`
- Restart simulator: `xcrun simctl shutdown all` then boot again

### Screenshots Show Wrong State
- Wait longer for tiles/UI to load (map tiles take time)
- Use `sleep 8` or longer between launch and screenshot

### Debug Prints Not Visible
- Use file-based debugging instead of `print()`
- Write to `FileManager.default.temporaryDirectory`
