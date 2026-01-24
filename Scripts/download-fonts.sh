#!/bin/bash
# Download font glyphs for offline use
set -e

FONTS_DIR="MapOutClone/Resources/fonts"
BASE_URL="https://tiles.openfreemap.org/fonts"
FONT_STACKS=("Noto Sans Regular" "Noto Sans Italic" "Noto Sans Bold")

# Ranges 0-2047: Latin, Greek, Cyrillic, Arabic, Hebrew, Thai, and more
RANGES=("0-255" "256-511" "512-767" "768-1023" "1024-1279" "1280-1535" "1536-1791" "1792-2047")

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
