#!/bin/bash
# Download font glyphs for offline use
set -e

FONTS_DIR="MapOutClone/Resources/fonts"
BASE_URL="https://tiles.openfreemap.org/fonts"
FONT_STACKS=("Noto Sans Regular" "Noto Sans Italic" "Noto Sans Bold")

# Character ranges: 0-1023 covers Basic Latin through Greek
RANGES=("0-255" "256-511" "512-767" "768-1023")

mkdir -p "$FONTS_DIR"

for font in "${FONT_STACKS[@]}"; do
    font_dir="$FONTS_DIR/$font"
    mkdir -p "$font_dir"

    for range in "${RANGES[@]}"; do
        url="$BASE_URL/$(echo "$font" | sed 's/ /%20/g')/$range.pbf"
        output="$font_dir/$range.pbf"

        if [ -f "$output" ]; then
            echo "Skipping $font/$range.pbf (already exists)"
        else
            echo "Downloading $font/$range.pbf..."
            curl -sS -o "$output" "$url"
        fi
    done
done

echo "Done! Fonts downloaded to $FONTS_DIR"
du -sh "$FONTS_DIR"
