#!/bin/bash
# Screenshot automation tool for MapOutClone
# Usage: ./take-screenshot.sh [scenario_id] [options]
#
# Examples:
#   ./take-screenshot.sh default_map
#   ./take-screenshot.sh all
#   ./take-screenshot.sh all --record
#   ./take-screenshot.sh custom --lat 48.8566 --lon 2.3522 --zoom 12 --view gridDownload

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SCHEME="MapOutCloneTests"
DESTINATION="platform=iOS Simulator,name=iPhone 17"
SNAPSHOTS_DIR="$PROJECT_DIR/MapOutCloneTests/Snapshots/__Snapshots__/ScreenshotTests"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

usage() {
    echo -e "${BLUE}Screenshot Automation Tool for MapOutClone${NC}"
    echo ""
    echo "Usage: $0 <scenario_id|all|custom> [options]"
    echo ""
    echo -e "${YELLOW}Predefined scenarios:${NC}"
    echo "  default_map              Default Switzerland view"
    echo "  paris_download_mode      Grid download view in Paris"
    echo "  with_downloaded_regions  Map with downloaded areas"
    echo "  regions_list_populated   Offline regions list with items"
    echo "  regions_list_empty       Offline regions list when empty"
    echo "  all                      Run all predefined scenarios"
    echo ""
    echo -e "${YELLOW}Options:${NC}"
    echo "  --record                 Record new reference snapshots"
    echo ""
    echo -e "${YELLOW}Custom scenario options:${NC}"
    echo "  --lat <latitude>         Map center latitude"
    echo "  --lon <longitude>        Map center longitude"
    echo "  --zoom <level>           Zoom level (default: 8)"
    echo "  --view <type>            View type: content|gridDownload|regionsList"
    echo "  --style <name>           Map style: standard|terrain"
    echo "  --device <type>          Device: iPhone15Pro|iPhoneProMax|iPadPro"
    echo ""
    echo -e "${YELLOW}Output:${NC}"
    echo "  Screenshots are saved to: $SNAPSHOTS_DIR"
    echo ""
    echo -e "${YELLOW}Examples:${NC}"
    echo "  $0 default_map"
    echo "  $0 all --record"
    echo "  $0 custom --lat 48.8566 --lon 2.3522 --zoom 12 --view gridDownload"
}

# Map scenario ID to test function name
get_test_name() {
    local scenario_id=$1
    case "$scenario_id" in
        default_map)
            echo "testDefaultMap"
            ;;
        paris_download_mode)
            echo "testParisDownloadMode"
            ;;
        with_downloaded_regions)
            echo "testWithDownloadedRegions"
            ;;
        regions_list_populated)
            echo "testRegionsListPopulated"
            ;;
        regions_list_empty)
            echo "testRegionsListEmpty"
            ;;
        all)
            echo "testAllScenarios"
            ;;
        custom)
            echo "testCustomScenario"
            ;;
        *)
            echo ""
            ;;
    esac
}

run_test() {
    local test_name=$1
    local record_mode=$2

    echo -e "${YELLOW}Running screenshot test: $test_name${NC}"

    local env_prefix=""
    if [ "$record_mode" == "--record" ]; then
        env_prefix="SNAPSHOT_TESTING_RECORD=all"
    fi

    if [ -n "$SCREENSHOT_SCENARIO" ]; then
        env_prefix="$env_prefix SCREENSHOT_SCENARIO='$SCREENSHOT_SCENARIO'"
    fi

    # Build command
    local cmd="xcodebuild test \
        -project '$PROJECT_DIR/MapOutClone.xcodeproj' \
        -scheme '$SCHEME' \
        -destination '$DESTINATION' \
        -only-testing:MapOutCloneTests/ScreenshotTests/$test_name \
        2>&1"

    # Add environment prefix if needed
    if [ -n "$env_prefix" ]; then
        cmd="$env_prefix $cmd"
    fi

    # Check if xcbeautify is available
    if command -v xcbeautify &> /dev/null; then
        eval "$cmd | xcbeautify" || true
    else
        eval "$cmd" | grep -E "(Test Case|passed|failed|error:)" || true
    fi

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}Screenshot test completed!${NC}"
        if [ -d "$SNAPSHOTS_DIR" ]; then
            echo -e "${GREEN}Screenshots saved to: $SNAPSHOTS_DIR${NC}"
            ls -la "$SNAPSHOTS_DIR" 2>/dev/null || true
        fi
    else
        echo -e "${RED}Screenshot test failed${NC}"
        return 1
    fi
}

# Parse arguments
SCENARIO_ID="${1:-}"
shift || true

RECORD_MODE=""
CUSTOM_LAT=""
CUSTOM_LON=""
CUSTOM_ZOOM="8"
CUSTOM_VIEW="content"
CUSTOM_STYLE="standard"
CUSTOM_DEVICE="iPhone15Pro"

while [[ $# -gt 0 ]]; do
    case $1 in
        --lat)
            CUSTOM_LAT="$2"
            shift 2
            ;;
        --lon)
            CUSTOM_LON="$2"
            shift 2
            ;;
        --zoom)
            CUSTOM_ZOOM="$2"
            shift 2
            ;;
        --view)
            CUSTOM_VIEW="$2"
            shift 2
            ;;
        --style)
            CUSTOM_STYLE="$2"
            shift 2
            ;;
        --device)
            CUSTOM_DEVICE="$2"
            shift 2
            ;;
        --record)
            RECORD_MODE="--record"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            usage
            exit 1
            ;;
    esac
done

# Show usage if no scenario provided
if [ -z "$SCENARIO_ID" ]; then
    usage
    exit 1
fi

# Get test name for scenario
TEST_NAME=$(get_test_name "$SCENARIO_ID")

if [ -z "$TEST_NAME" ]; then
    echo -e "${RED}Unknown scenario: $SCENARIO_ID${NC}"
    echo ""
    usage
    exit 1
fi

# Handle custom scenario
if [ "$SCENARIO_ID" == "custom" ]; then
    if [ -z "$CUSTOM_LAT" ] || [ -z "$CUSTOM_LON" ]; then
        echo -e "${RED}Error: --lat and --lon are required for custom scenario${NC}"
        exit 1
    fi

    # Build JSON scenario config
    SCREENSHOT_SCENARIO=$(cat <<EOF
{
    "id": "custom_$(date +%s)",
    "viewType": "$CUSTOM_VIEW",
    "latitude": $CUSTOM_LAT,
    "longitude": $CUSTOM_LON,
    "zoom": $CUSTOM_ZOOM,
    "style": "$CUSTOM_STYLE",
    "device": "$CUSTOM_DEVICE"
}
EOF
)
    export SCREENSHOT_SCENARIO
    echo -e "${BLUE}Custom scenario configuration:${NC}"
    echo "$SCREENSHOT_SCENARIO"
fi

# Ensure snapshots directory exists
mkdir -p "$SNAPSHOTS_DIR"

# Run the test
run_test "$TEST_NAME" "$RECORD_MODE"

echo -e "${GREEN}Done!${NC}"
