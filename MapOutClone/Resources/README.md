# Resources

## Base Tiles (`world-base.mbtiles`)

This directory should contain `world-base.mbtiles` - a bundled MBTiles file for zoom levels 0-6 used for base map rendering.

### Where to Get It

You can either:

1. **Generate your own** using [tilemaker](https://github.com/systemed/tilemaker) or similar tools
2. **Download pre-made tiles** from [OpenMapTiles](https://openmaptiles.org/) or similar sources
3. **Skip it temporarily** - The app will work without base tiles, but may have gaps at low zoom levels

### Expected Format

- **File name**: `world-base.mbtiles`
- **Zoom range**: 0-6
- **Format**: MBTiles (SQLite database with vector tiles)
- **Size**: ~100-200MB

**Note**: This file is not included in the repository due to its size (>100MB). It's listed in `.gitignore`.
