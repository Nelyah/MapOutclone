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
        let tileXRanges = GeoTileMath.tileXRanges(
            westLongitude: bounds.southwest.longitude,
            eastLongitude: bounds.northeast.longitude,
            zoom: zoom
        )
        guard let tileYRange = GeoTileMath.tileYRange(
            southLatitude: bounds.southwest.latitude,
            northLatitude: bounds.northeast.latitude,
            zoom: zoom
        ) else {
            return []
        }

        var cells: [GridCell] = []

        for range in tileXRanges {
            for tileX in range {
                for tileY in tileYRange {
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

    // Longitude and Mercator math is centralized in `GeoTileMath`.
}
