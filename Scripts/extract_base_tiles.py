#!/usr/bin/env python3
"""
Extract base tiles (zoom 1-6) from OpenFreeMap planet MBTiles.

This script creates a smaller MBTiles file containing only zoom levels 1-6,
suitable for bundling in the iOS app as an offline base map.

Usage:
    1. Download the planet MBTiles from OpenFreeMap:
       https://btrfs.openfreemap.com/areas/planet/{version}/tiles.mbtiles
       (Check https://btrfs.openfreemap.com/files.txt for latest version)

    2. Run this script:
       python3 extract_base_tiles.py planet.mbtiles world-base.mbtiles

The output file will contain ~5,460 tiles (zoom 1-6) and be approximately 100-200MB.
"""

import argparse
import os
import sqlite3
import sys
from pathlib import Path


def get_tile_count_per_zoom(min_zoom: int, max_zoom: int) -> dict[int, int]:
    """Calculate expected tile count for each zoom level."""
    counts = {}
    for z in range(min_zoom, max_zoom + 1):
        # At zoom z, there are 2^z tiles in each dimension
        tiles_per_dimension = 2 ** z
        counts[z] = tiles_per_dimension * tiles_per_dimension
    return counts


def extract_tiles(
    input_path: str,
    output_path: str,
    min_zoom: int = 1,
    max_zoom: int = 6
) -> None:
    """
    Extract tiles from input MBTiles to output MBTiles.

    Args:
        input_path: Path to source MBTiles file (planet tiles)
        output_path: Path to output MBTiles file
        min_zoom: Minimum zoom level to include
        max_zoom: Maximum zoom level to include
    """
    if not os.path.exists(input_path):
        print(f"Error: Input file not found: {input_path}")
        sys.exit(1)

    if os.path.exists(output_path):
        print(f"Output file already exists: {output_path}")
        response = input("Overwrite? (y/n): ")
        if response.lower() != 'y':
            print("Aborted.")
            sys.exit(0)
        os.remove(output_path)

    expected_counts = get_tile_count_per_zoom(min_zoom, max_zoom)
    total_expected = sum(expected_counts.values())
    print(f"Expected tiles for zoom {min_zoom}-{max_zoom}: {total_expected:,}")

    # Connect to databases
    src_conn = sqlite3.connect(input_path)
    dst_conn = sqlite3.connect(output_path)

    src_cursor = src_conn.cursor()
    dst_cursor = dst_conn.cursor()

    # Create MBTiles schema in output
    dst_cursor.execute("""
        CREATE TABLE metadata (
            name TEXT,
            value TEXT
        )
    """)

    dst_cursor.execute("""
        CREATE TABLE tiles (
            zoom_level INTEGER,
            tile_column INTEGER,
            tile_row INTEGER,
            tile_data BLOB
        )
    """)

    dst_cursor.execute("""
        CREATE UNIQUE INDEX tile_index ON tiles (
            zoom_level, tile_column, tile_row
        )
    """)

    # Copy metadata
    print("Copying metadata...")
    src_cursor.execute("SELECT name, value FROM metadata")
    metadata = src_cursor.fetchall()

    # Update metadata for our subset
    metadata_dict = dict(metadata)
    metadata_dict['name'] = 'OpenFreeMap Base Tiles'
    metadata_dict['description'] = f'Base map tiles zoom {min_zoom}-{max_zoom}'
    metadata_dict['minzoom'] = str(min_zoom)
    metadata_dict['maxzoom'] = str(max_zoom)

    for name, value in metadata_dict.items():
        dst_cursor.execute("INSERT INTO metadata VALUES (?, ?)", (name, value))

    # Copy tiles for specified zoom levels
    print(f"Extracting tiles for zoom levels {min_zoom}-{max_zoom}...")

    copied = 0
    for zoom in range(min_zoom, max_zoom + 1):
        print(f"  Zoom {zoom}: ", end="", flush=True)

        src_cursor.execute(
            "SELECT zoom_level, tile_column, tile_row, tile_data "
            "FROM tiles WHERE zoom_level = ?",
            (zoom,)
        )

        tiles = src_cursor.fetchall()
        count = len(tiles)

        for tile in tiles:
            dst_cursor.execute(
                "INSERT INTO tiles VALUES (?, ?, ?, ?)",
                tile
            )
            copied += 1

        expected = expected_counts.get(zoom, 0)
        status = "OK" if count == expected else f"WARN: expected {expected}"
        print(f"{count:,} tiles ({status})")

    # Commit and close
    dst_conn.commit()

    # Get file sizes
    src_size = os.path.getsize(input_path)
    dst_size = os.path.getsize(output_path)

    print(f"\nDone!")
    print(f"  Source size: {src_size / (1024**3):.2f} GB")
    print(f"  Output size: {dst_size / (1024**2):.2f} MB")
    print(f"  Tiles copied: {copied:,}")
    print(f"  Output: {output_path}")

    src_conn.close()
    dst_conn.close()


def main():
    parser = argparse.ArgumentParser(
        description="Extract base tiles (zoom 1-6) from OpenFreeMap planet MBTiles"
    )
    parser.add_argument(
        "input",
        help="Path to source planet MBTiles file"
    )
    parser.add_argument(
        "output",
        help="Path to output base tiles MBTiles file"
    )
    parser.add_argument(
        "--min-zoom",
        type=int,
        default=1,
        help="Minimum zoom level (default: 1)"
    )
    parser.add_argument(
        "--max-zoom",
        type=int,
        default=6,
        help="Maximum zoom level (default: 6)"
    )

    args = parser.parse_args()

    extract_tiles(
        args.input,
        args.output,
        args.min_zoom,
        args.max_zoom
    )


if __name__ == "__main__":
    main()
