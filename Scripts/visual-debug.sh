#!/bin/bash
# Visual Debug Script - Launches the app and captures screenshots with real map tiles
#
# Usage:
#   ./Scripts/visual-debug.sh [command]
#
# Commands:
#   capture     - Launch app and capture screenshots at various zoom levels
#   screenshot  - Take a single screenshot of the current state
#   zoom-in     - Zoom in and capture
#   zoom-out    - Zoom out and capture
#   help        - Show this help
#
# Screenshots are saved to: /tmp/MapOutClone_Screenshots/

set -e

# Configuration
SIMULATOR_NAME="iPhone 17 Pro"
BUNDLE_ID="com.nelyah.MapOutClone"
SCREENSHOT_DIR="/tmp/MapOutClone_Screenshots"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

# Create screenshot directory
mkdir -p "$SCREENSHOT_DIR"

# Get the booted simulator UDID
get_simulator_udid() {
    xcrun simctl list devices | grep "$SIMULATOR_NAME" | grep -i "booted" | head -1 | grep -oE '[A-F0-9-]{36}'
}

# Boot simulator if needed
boot_simulator() {
    local udid
    udid=$(xcrun simctl list devices | grep "$SIMULATOR_NAME" | head -1 | grep -oE '[A-F0-9-]{36}')

    if [ -z "$udid" ]; then
        echo "Error: Simulator '$SIMULATOR_NAME' not found"
        exit 1
    fi

    local state
    state=$(xcrun simctl list devices | grep "$udid" | grep -oE '\(Booted\)' || true)

    if [ -z "$state" ]; then
        echo "Booting simulator $SIMULATOR_NAME..."
        xcrun simctl boot "$udid"
        sleep 5
    fi

    echo "$udid"
}

# Build and install the app
build_and_install() {
    echo "Building app..."
    xcodebuild -project "$PROJECT_DIR/MapOutClone.xcodeproj" \
        -scheme MapOutClone \
        -destination "platform=iOS Simulator,name=$SIMULATOR_NAME" \
        -configuration Debug \
        build 2>&1 | tail -5

    echo "Installing app..."
    local app_path
    app_path=$(find ~/Library/Developer/Xcode/DerivedData/MapOutClone-*/Build/Products/Debug-iphonesimulator -name "MapOutClone.app" -type d | head -1)

    if [ -n "$app_path" ]; then
        xcrun simctl install booted "$app_path"
    else
        echo "Warning: Could not find built app, assuming already installed"
    fi
}

# Launch the app
launch_app() {
    echo "Launching app..."
    xcrun simctl launch booted "$BUNDLE_ID" 2>/dev/null || true
    sleep 3
}

# Take a screenshot
take_screenshot() {
    local name="${1:-screenshot}"
    local timestamp
    timestamp=$(date +%Y%m%d_%H%M%S)
    local filename="$SCREENSHOT_DIR/${name}_${timestamp}.png"

    xcrun simctl io booted screenshot "$filename"
    echo "Screenshot saved: $filename"
    echo "$filename"
}

# Simulate a pinch gesture (zoom)
# Note: simctl doesn't directly support pinch, so we use touch events
simulate_zoom_in() {
    echo "Zooming in (double-tap to zoom)..."
    # Double-tap at center to zoom in
    local udid
    udid=$(get_simulator_udid)

    # Use AppleScript to send double-tap via Simulator app
    osascript <<EOF
tell application "Simulator"
    activate
end tell
delay 0.5
tell application "System Events"
    tell process "Simulator"
        -- Double click at center of window
        set windowPos to position of window 1
        set windowSize to size of window 1
        set centerX to (item 1 of windowPos) + ((item 1 of windowSize) / 2)
        set centerY to (item 2 of windowPos) + ((item 2 of windowSize) / 2)

        click at {centerX, centerY}
        delay 0.1
        click at {centerX, centerY}
    end tell
end tell
EOF
    sleep 2
}

# Alternative zoom using keyboard shortcuts in Simulator
simulate_pinch_zoom() {
    local direction="${1:-in}"
    echo "Simulating pinch zoom $direction..."

    osascript <<EOF
tell application "Simulator"
    activate
end tell
delay 0.3
tell application "System Events"
    tell process "Simulator"
        set frontmost to true
        -- Hold Option and drag for pinch gesture simulation
        -- This is a workaround using key commands
        if "$direction" = "in" then
            key code 24 using {command down, shift down}  -- Cmd+Shift++ (zoom in)
        else
            key code 27 using {command down}  -- Cmd+- (zoom out)
        end if
    end tell
end tell
EOF
    sleep 2
}

# Wait for map to load
wait_for_map() {
    local wait_time="${1:-5}"
    echo "Waiting ${wait_time}s for map tiles to load..."
    sleep "$wait_time"
}

# Main capture session
capture_session() {
    echo "=== Visual Debug Capture Session ==="
    echo "Screenshots will be saved to: $SCREENSHOT_DIR"
    echo ""

    # Boot and prepare
    boot_simulator
    build_and_install
    launch_app

    # Initial wait for app and map to load
    wait_for_map 8

    # Capture initial state
    echo ""
    echo "1. Capturing initial map view..."
    take_screenshot "01_initial"

    # Zoom in several times
    for i in 1 2 3 4 5; do
        echo ""
        echo "2.$i Zooming in (level $i)..."
        simulate_zoom_in
        wait_for_map 3
        take_screenshot "02_zoom_in_$i"
    done

    echo ""
    echo "=== Capture session complete ==="
    echo "Screenshots saved to: $SCREENSHOT_DIR"
    /bin/ls -la "$SCREENSHOT_DIR"
}

# Quick single screenshot
quick_screenshot() {
    local udid
    udid=$(get_simulator_udid)

    if [ -z "$udid" ]; then
        echo "No booted simulator found. Boot one first."
        exit 1
    fi

    take_screenshot "${1:-quick}"
}

# Show help
show_help() {
    head -20 "$0" | tail -18
}

# Main entry point
case "${1:-capture}" in
    capture)
        capture_session
        ;;
    screenshot)
        quick_screenshot "${2:-manual}"
        ;;
    zoom-in)
        simulate_zoom_in
        wait_for_map 2
        quick_screenshot "zoomed_in"
        ;;
    zoom-out)
        simulate_pinch_zoom "out"
        wait_for_map 2
        quick_screenshot "zoomed_out"
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo "Unknown command: $1"
        show_help
        exit 1
        ;;
esac
