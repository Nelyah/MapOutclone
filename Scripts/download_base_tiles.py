#!/usr/bin/env python3
"""
Download base tiles (zoom 0-6) directly from OpenFreeMap.

This script downloads vector tiles for zoom levels 0-6 directly from the
OpenFreeMap tile server and creates an MBTiles file for bundling in the iOS app.

Usage:
    python3 download_base_tiles.py [output.mbtiles]

The output file will contain ~5,461 tiles (zoom 0-6) and be approximately 50-150MB.
"""

import argparse
import json
import os
import sqlite3
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from typing import Optional, Tuple

# OpenFreeMap tile URL template
# Check https://tiles.openfreemap.org/planet for the latest version
TILE_URL_TEMPLATE = "https://tiles.openfreemap.org/planet/20260114_001001_pt/{z}/{x}/{y}.pbf"

# Default zoom range
DEFAULT_MIN_ZOOM = 0
DEFAULT_MAX_ZOOM = 6

# Download settings
MAX_WORKERS = 8
REQUEST_TIMEOUT = 30
RETRY_ATTEMPTS = 3
RETRY_DELAY = 1


def get_tile_count_per_zoom(min_zoom: int, max_zoom: int) -> dict:
    """Calculate expected tile count for each zoom level."""
    counts = {}
    for z in range(min_zoom, max_zoom + 1):
        tiles_per_dimension = 2 ** z
        counts[z] = tiles_per_dimension * tiles_per_dimension
    return counts


def generate_tile_coordinates(min_zoom: int, max_zoom: int):
    """Generate all tile coordinates for the given zoom range."""
    for z in range(min_zoom, max_zoom + 1):
        max_tile = 2 ** z
        for x in range(max_tile):
            for y in range(max_tile):
                yield (z, x, y)


def download_tile(z: int, x: int, y: int) -> Tuple[int, int, int, Optional[bytes]]:
    """Download a single tile with retries."""
    url = TILE_URL_TEMPLATE.format(z=z, x=x, y=y)

    for attempt in range(RETRY_ATTEMPTS):
        try:
            request = urllib.request.Request(
                url,
                headers={"User-Agent": "MapOutClone/1.0 (iOS offline map bundler)"}
            )
            with urllib.request.urlopen(request, timeout=REQUEST_TIMEOUT) as response:
                data = response.read()
                return (z, x, y, data)
        except Exception as e:
            if attempt < RETRY_ATTEMPTS - 1:
                time.sleep(RETRY_DELAY)
            else:
                print(f"  Failed to download tile {z}/{x}/{y}: {e}")
                return (z, x, y, None)

    return (z, x, y, None)


def create_mbtiles(output_path: str, min_zoom: int, max_zoom: int) -> None:
    """Download tiles and create MBTiles file."""
    # Validate zoom levels
    if min_zoom < 0 or max_zoom > 14:
        print(f"Error: Zoom levels must be between 0 and 14")
        sys.exit(1)
    if min_zoom > max_zoom:
        print(f"Error: min_zoom ({min_zoom}) must be <= max_zoom ({max_zoom})")
        sys.exit(1)

    if os.path.exists(output_path):
        print(f"Output file already exists: {output_path}")
        response = input("Overwrite? (y/n): ")
        if response.lower() != 'y':
            print("Aborted.")
            sys.exit(0)
        os.remove(output_path)

    # Ensure parent directory exists
    output_dir = os.path.dirname(output_path)
    if output_dir and not os.path.exists(output_dir):
        os.makedirs(output_dir)

    expected_counts = get_tile_count_per_zoom(min_zoom, max_zoom)
    total_expected = sum(expected_counts.values())
    print(f"Downloading tiles for zoom {min_zoom}-{max_zoom}: {total_expected:,} tiles")

    # Create MBTiles database
    conn = sqlite3.connect(output_path)
    cursor = conn.cursor()

    # Create MBTiles schema
    cursor.execute("""
        CREATE TABLE metadata (
            name TEXT,
            value TEXT
        )
    """)

    cursor.execute("""
        CREATE TABLE tiles (
            zoom_level INTEGER,
            tile_column INTEGER,
            tile_row INTEGER,
            tile_data BLOB
        )
    """)

    cursor.execute("""
        CREATE UNIQUE INDEX tile_index ON tiles (
            zoom_level, tile_column, tile_row
        )
    """)

    # Add metadata (OpenMapTiles schema layers)
    metadata = {
        'name': 'OpenFreeMap Base Tiles',
        'format': 'pbf',
        'type': 'baselayer',
        'version': '1.0',
        'description': f'OpenFreeMap vector tiles zoom {min_zoom}-{max_zoom}',
        'minzoom': str(min_zoom),
        'maxzoom': str(max_zoom),
        'bounds': '-180,-85.0511,180,85.0511',
        'center': '0,0,2',
        'attribution': '© OpenFreeMap © OpenMapTiles © OpenStreetMap contributors',
        'json': json.dumps({
            "vector_layers": [
                {"id": "water", "minzoom": 0, "maxzoom": 14},
                {"id": "water_name", "minzoom": 0, "maxzoom": 14},
                {"id": "landcover", "minzoom": 0, "maxzoom": 14},
                {"id": "landuse", "minzoom": 4, "maxzoom": 14},
                {"id": "park", "minzoom": 4, "maxzoom": 14},
                {"id": "boundary", "minzoom": 0, "maxzoom": 14},
                {"id": "aeroway", "minzoom": 10, "maxzoom": 14},
                {"id": "transportation", "minzoom": 4, "maxzoom": 14},
                {"id": "transportation_name", "minzoom": 6, "maxzoom": 14},
                {"id": "building", "minzoom": 13, "maxzoom": 14},
                {"id": "housenumber", "minzoom": 13, "maxzoom": 14},
                {"id": "poi", "minzoom": 11, "maxzoom": 14},
                {"id": "place", "minzoom": 0, "maxzoom": 14},
                {"id": "mountain_peak", "minzoom": 7, "maxzoom": 14},
                {"id": "aerodrome_label", "minzoom": 8, "maxzoom": 14},
            ]
        })
    }

    for name, value in metadata.items():
        cursor.execute("INSERT INTO metadata VALUES (?, ?)", (name, value))

    conn.commit()

    # Download tiles
    print(f"Downloading with {MAX_WORKERS} parallel workers...")
    tiles_downloaded = 0
    tiles_failed = 0
    start_time = time.time()

    tile_coords = list(generate_tile_coordinates(min_zoom, max_zoom))

    try:
        with ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
            futures = {
                executor.submit(download_tile, z, x, y): (z, x, y)
                for z, x, y in tile_coords
            }

            for future in as_completed(futures):
                z, x, y, data = future.result()

                if data:
                    # MBTiles uses TMS y-coordinate (flipped)
                    tms_y = (2 ** z) - 1 - y
                    cursor.execute(
                        "INSERT INTO tiles VALUES (?, ?, ?, ?)",
                        (z, x, tms_y, data)
                    )
                    tiles_downloaded += 1
                else:
                    tiles_failed += 1

                # Progress update
                total_processed = tiles_downloaded + tiles_failed
                if total_processed % 100 == 0 or total_processed == total_expected:
                    elapsed = time.time() - start_time
                    rate = total_processed / elapsed if elapsed > 0 else 0
                    print(f"  Progress: {total_processed:,}/{total_expected:,} tiles "
                          f"({rate:.1f} tiles/sec)")

    except KeyboardInterrupt:
        print("\n\nInterrupted! Saving progress...")
    finally:
        conn.commit()
        conn.close()

    # Summary
    elapsed = time.time() - start_time
    file_size = os.path.getsize(output_path)

    print(f"\nDone!")
    print(f"  Tiles downloaded: {tiles_downloaded:,}")
    print(f"  Tiles failed: {tiles_failed:,}")
    print(f"  Time elapsed: {elapsed:.1f} seconds")
    print(f"  Output size: {file_size / (1024**2):.2f} MB")
    print(f"  Output: {output_path}")

    if tiles_failed > 0:
        print(f"\nWarning: {tiles_failed} tiles failed to download.")
        print("The MBTiles file may have gaps at some locations.")


def main():
    parser = argparse.ArgumentParser(
        description="Download base tiles (zoom 0-6) from OpenFreeMap"
    )
    parser.add_argument(
        "output",
        nargs="?",
        default="world-base.mbtiles",
        help="Path to output MBTiles file (default: world-base.mbtiles)"
    )
    parser.add_argument(
        "--min-zoom",
        type=int,
        default=DEFAULT_MIN_ZOOM,
        help=f"Minimum zoom level (default: {DEFAULT_MIN_ZOOM})"
    )
    parser.add_argument(
        "--max-zoom",
        type=int,
        default=DEFAULT_MAX_ZOOM,
        help=f"Maximum zoom level (default: {DEFAULT_MAX_ZOOM})"
    )

    args = parser.parse_args()

    create_mbtiles(args.output, args.min_zoom, args.max_zoom)


if __name__ == "__main__":
    main()
