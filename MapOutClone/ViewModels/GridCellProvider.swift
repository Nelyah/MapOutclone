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
    func cellsInBounds(_ bounds: CoordinateBounds, zoom: Int) -> [GridCell] {
        let tileCount = Double(1 << zoom)

        // Calculate tile range for longitude (simple linear)
        let minTileX = Int(floor((bounds.southwest.longitude + 180) / 360 * tileCount))
        let maxTileX = Int(floor((bounds.northeast.longitude + 180) / 360 * tileCount))

        // Calculate tile range for latitude (Mercator projection)
        // Note: lower latitude = higher tile Y (tiles count from north)
        let swLatRad = bounds.southwest.latitude * .pi / 180
        let neLatRad = bounds.northeast.latitude * .pi / 180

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
