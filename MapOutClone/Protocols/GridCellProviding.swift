import CoreLocation
import Foundation

/// Protocol for grid cell calculations.
/// Enables dependency injection and mocking in tests.
protocol GridCellProviding: Sendable {
    /// Returns the grid cell containing the given coordinate at the specified zoom level.
    /// - Parameters:
    ///   - coordinate: Geographic coordinate
    ///   - zoom: Zoom level (8, 9, or 10)
    /// - Returns: The grid cell containing the coordinate
    func cellAt(coordinate: CLLocationCoordinate2D, zoom: Int) -> GridCell

    /// Returns all grid cells that intersect the given bounds at the specified zoom level.
    /// - Parameters:
    ///   - bounds: Geographic bounds to query
    ///   - zoom: Zoom level (8, 9, or 10)
    /// - Returns: Array of grid cells intersecting the bounds
    func cellsInBounds(_ bounds: CoordinateBounds, zoom: Int) -> [GridCell]

    /// Returns the geographic bounds of a grid cell.
    /// - Parameter cell: The grid cell
    /// - Returns: Geographic bounds of the cell
    func boundsFor(cell: GridCell) -> CoordinateBounds

    /// Determines the appropriate grid zoom level for the given map zoom.
    /// - Parameter mapZoom: The current map zoom level
    /// - Returns: Grid zoom level (8, 9, or 10)
    func displayGridZoom(forMapZoom mapZoom: Double) -> Int
}
