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

        // Clamp coordinates to valid Mercator ranges
        let swLat = min(max(bounds.southwest.latitude, -85.051129), 85.051129)
        let neLat = min(max(bounds.northeast.latitude, -85.051129), 85.051129)
        let swLon = min(max(bounds.southwest.longitude, -180.0), 180.0)
        let neLon = min(max(bounds.northeast.longitude, -180.0), 180.0)

        // Calculate tile range for longitude (simple linear)
        let minTileX = Int(floor((swLon + 180) / 360 * tileCount))
        let maxTileX = Int(floor((neLon + 180) / 360 * tileCount))

        // Calculate tile range for latitude (Mercator projection)
        // Note: lower latitude = higher tile Y (tiles count from north)
        let swLatRad = swLat * .pi / 180
        let neLatRad = neLat * .pi / 180

        let maxTileY = Int(floor((1 - log(tan(swLatRad) + 1 / cos(swLatRad)) / .pi) / 2 * tileCount))
        let minTileY = Int(floor((1 - log(tan(neLatRad) + 1 / cos(neLatRad)) / .pi) / 2 * tileCount))

        var cells: [GridCell] = []

        for tileX in minTileX ... maxTileX {
            for tileY in minTileY ... maxTileY {
                cells.append(GridCell(tileX: tileX, tileY: tileY, zoom: zoom))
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
}
