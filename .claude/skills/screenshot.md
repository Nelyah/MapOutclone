# Screenshot and UI Control Skill

Use this skill to take screenshots of the iOS app and control the simulator for visual debugging.

## Quick Screenshot

```bash
# 1. Ensure simulator is running
xcrun simctl boot "iPhone 17" 2>/dev/null || true

# 2. Take screenshot
xcrun simctl io "iPhone 17" screenshot /tmp/MapOutClone_Screenshots/screenshot.png

# 3. Read the screenshot with the Read tool to view it
```

## Full Workflow: Build, Launch, Screenshot

```bash
# Build
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone \
  -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -3

# Install
xcrun simctl install "iPhone 17" \
  /Users/chloe/Library/Developer/Xcode/DerivedData/MapOutClone-fybsdvtwklyysachidlxzuytqekd/Build/Products/Debug-iphonesimulator/MapOutClone.app

# Launch (IMPORTANT: correct bundle ID)
xcrun simctl terminate "iPhone 17" com.nelyah.MapOutClone 2>/dev/null || true
xcrun simctl launch "iPhone 17" com.nelyah.MapOutClone

# Wait for map tiles to load
sleep 8

# Screenshot
mkdir -p /tmp/MapOutClone_Screenshots
xcrun simctl io "iPhone 17" screenshot /tmp/MapOutClone_Screenshots/screenshot.png
```

Then use the **Read tool** on `/tmp/MapOutClone_Screenshots/screenshot.png` to view it.

## Important Notes

- **Bundle ID**: `com.nelyah.MapOutClone` (not com.dequeker)
- **Wait time**: Map tiles take 5-10 seconds to load after launch
- **print() doesn't work**: Use file-based debugging instead (see below)

## File-Based Debugging

Since `print()` statements don't appear in simctl output, write debug info to files:

```swift
// Add this in Swift code where you need debugging
let debugPath = FileManager.default.temporaryDirectory.appendingPathComponent("debug.txt")
let info = "zoom: \(zoom), regions: \(regions.count)"
try? info.write(to: debugPath, atomically: true, encoding: .utf8)
```

Then find and read the file:
```bash
find ~/Library/Developer/CoreSimulator/Devices -name "debug.txt" 2>/dev/null | head -1 | xargs cat
```

## Simulator Control

```bash
# List simulators
xcrun simctl list devices available | grep iPhone

# Boot simulator
xcrun simctl boot "iPhone 17"

# Open Simulator app (to see the UI)
open -a Simulator

# Shutdown
xcrun simctl shutdown "iPhone 17"

# Fresh restart
xcrun simctl shutdown all && sleep 2 && xcrun simctl boot "iPhone 17" && open -a Simulator
```

## Automated Screenshot Tests

Run swift-snapshot-testing based tests:
```bash
xcodebuild test -project MapOutClone.xcodeproj -scheme MapOutCloneTests \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:MapOutCloneTests/ScreenshotTests
```

Reference images are in: `MapOutCloneTests/Snapshots/__Snapshots__/`
