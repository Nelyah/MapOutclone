import CoreLocation
import Foundation

/// Stateless utility for grid cell calculations.
/// Conforms to GridCellProviding protocol for testability.
struct GridCellProvider: GridCellProviding, Sendable {
    // MARK: - GridCellProviding

    /// Returns the grid cell containing the given coordinate at the specified zoom level.
    func cellAt(coordinate: CLLocationCoordinate2D, zoom: Int) -> GridCell {
        GridCell.from(coordinate: coordinate, zoom: zoom)
    }

    /// Returns all grid cells that intersect the given bounds at the specified zoom level.
    ///
    /// Clamps input coordinates to valid ranges (latitude: -85.051 to 85.051,
    /// longitude: -180 to 180) to prevent division by zero at Mercator poles
    /// and invalid tile calculations.
    func cellsInBounds(_ bounds: CoordinateBounds, zoom: Int) -> [GridCell] {
        let tileCount = Double(1 << zoom)
        let maxTile = Int(tileCount) - 1

        // Clamp coordinates to valid Mercator ranges
        let swLat = min(max(bounds.southwest.latitude, -85.051129), 85.051129)
        let neLat = min(max(bounds.northeast.latitude, -85.051129), 85.051129)
        let swLon = min(max(bounds.southwest.longitude, -180.0), 180.0)
        let neLon = min(max(bounds.northeast.longitude, -180.0), 180.0)

        // Calculate tile ranges for longitude, accounting for antimeridian wrapping.
        let tileXRanges = xRanges(
            westLongitude: swLon,
            eastLongitude: neLon,
            tileCount: tileCount,
            maxTile: maxTile
        )

        // Calculate tile range for latitude (Mercator projection)
        // Note: lower latitude = higher tile Y (tiles count from north)
        let swLatRad = swLat * .pi / 180
        let neLatRad = neLat * .pi / 180

        let rawMaxTileY = Int(floor((1 - log(tan(swLatRad) + 1 / cos(swLatRad)) / .pi) / 2 * tileCount))
        let rawMinTileY = Int(floor((1 - log(tan(neLatRad) + 1 / cos(neLatRad)) / .pi) / 2 * tileCount))
        let maxTileY = min(max(rawMaxTileY, 0), maxTile)
        let minTileY = min(max(rawMinTileY, 0), maxTile)

        guard minTileY <= maxTileY else { return [] }

        var cells: [GridCell] = []

        for range in tileXRanges {
            for tileX in range {
                for tileY in minTileY ... maxTileY {
                    cells.append(GridCell(tileX: tileX, tileY: tileY, zoom: zoom))
                }
            }
        }

        return cells
    }

    /// Returns the geographic bounds of a grid cell.
    func boundsFor(cell: GridCell) -> CoordinateBounds {
        cell.bounds
    }

    /// Determines the appropriate grid zoom level for the given map zoom.
    func displayGridZoom(forMapZoom mapZoom: Double) -> Int {
        GridCell.displayGridZoom(forMapZoom: mapZoom)
    }

    /// Returns all tile-x ranges needed to cover a longitude span.
    ///
    /// For normal bounds (west <= east), returns one range.
    /// For antimeridian-wrapping bounds (west > east), returns two ranges:
    /// west...maxTile and 0...east.
    ///
    /// - Parameters:
    ///   - westLongitude: Western longitude edge in degrees.
    ///   - eastLongitude: Eastern longitude edge in degrees.
    ///   - tileCount: Number of tiles on one axis at this zoom.
    ///   - maxTile: Maximum valid tile index at this zoom.
    /// - Returns: Non-empty x-index ranges to iterate.
    private func xRanges(
        westLongitude: Double,
        eastLongitude: Double,
        tileCount: Double,
        maxTile: Int
    ) -> [ClosedRange<Int>] {
        let westTile = clampedTileX(for: westLongitude, tileCount: tileCount, maxTile: maxTile)
        let eastTile = clampedTileX(for: eastLongitude, tileCount: tileCount, maxTile: maxTile)

        if westLongitude <= eastLongitude {
            return [westTile ... eastTile]
        }

        return [westTile ... maxTile, 0 ... eastTile]
    }

    /// Converts longitude to tile-x index and clamps to valid range.
    ///
    /// - Parameters:
    ///   - longitude: Longitude in degrees.
    ///   - tileCount: Number of tiles on one axis at this zoom.
    ///   - maxTile: Maximum valid tile index at this zoom.
    /// - Returns: Tile-x index in range `0...maxTile`.
    private func clampedTileX(for longitude: Double, tileCount: Double, maxTile: Int) -> Int {
        let rawTileX = Int(floor((longitude + 180.0) / 360.0 * tileCount))
        return min(max(rawTileX, 0), maxTile)
    }
}
