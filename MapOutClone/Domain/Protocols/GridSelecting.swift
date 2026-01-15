import Foundation

/// Protocol for grid selection management.
/// Enables testing selection logic independently.
protocol GridSelecting: AnyObject {
    /// Currently selected cells at the base selection level.
    var selectedCells: Set<GridCell> { get }

    /// Toggle selection of a cell.
    /// If the cell is a parent cell (zoom 8 or 9), toggling it affects all descendants.
    /// - Parameter cell: The cell to toggle
    func toggleCell(_ cell: GridCell)

    /// Check if a cell is selected.
    /// A cell is considered selected if it or any of its ancestors is in the selection.
    /// - Parameter cell: The cell to check
    /// - Returns: True if the cell is selected
    func isSelected(_ cell: GridCell) -> Bool

    /// Select a cell programmatically.
    /// - Parameter cell: The cell to select
    func selectCell(_ cell: GridCell)

    /// Clear all selections.
    func clearSelection()
}
