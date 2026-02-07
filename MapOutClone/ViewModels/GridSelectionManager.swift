import CoreLocation
import Foundation
import Observation

/// Manages grid cell selection state for the download selection UI.
/// Implements hierarchical selection where selecting a parent cell automatically
/// selects all descendant cells.
@MainActor
@Observable
final class GridSelectionManager: GridSelecting {
    // MARK: - Properties

    /// Currently selected cells at the base selection level.
    /// Note: This stores the cells at whatever zoom level they were selected.
    /// Use `effectiveSelectedCells` to get the zoom 10 cells for download.
    private(set) var selectedCells: Set<GridCell> = []

    /// The offline manager used for size estimation.
    private let offlineManager: OfflineManaging

    // MARK: - Initialization

    /// Creates a new selection manager.
    /// - Parameter offlineManager: The offline manager for size estimation
    init(offlineManager: OfflineManaging) {
        self.offlineManager = offlineManager
    }

    // MARK: - GridSelecting Protocol

    /// Toggle selection of a cell.
    /// If the cell is a parent cell (zoom 8-12), toggling it affects all descendants.
    /// If a cell is implicitly selected via ancestor, toggling it "punches a hole" -
    /// removing the ancestor and selecting all siblings.
    func toggleCell(_ cell: GridCell) {
        if selectedCells.contains(cell) {
            // Direct selection - deselect the cell
            selectedCells.remove(cell)
            // Also remove any descendants that might have been selected
            removeDescendantsOf(cell)
        } else if let selectingAncestor = findSelectingAncestor(cell) {
            // Cell is selected via ancestor - "punch a hole"
            // 1. Remove the ancestor
            selectedCells.remove(selectingAncestor)
            // 2. Add all siblings at the same zoom level (excluding this cell)
            let siblings = selectingAncestor.allDescendants.filter {
                $0.zoom == cell.zoom && $0 != cell
            }
            // Only add siblings not already covered by another selection
            for sibling in siblings where !isSelectedViaAncestor(sibling) {
                selectedCells.insert(sibling)
            }
        } else {
            // Not selected at all - select the cell
            // First, remove any descendants (they'll be covered by this parent)
            removeDescendantsOf(cell)
            selectedCells.insert(cell)
        }
    }

    /// Check if a cell is selected.
    /// A cell is considered selected if it or any of its ancestors is in the selection.
    func isSelected(_ cell: GridCell) -> Bool {
        // Direct selection
        if selectedCells.contains(cell) {
            return true
        }

        // Check if selected via ancestor
        return isSelectedViaAncestor(cell)
    }

    /// Clear all selections.
    func clearSelection() {
        selectedCells.removeAll()
    }

    /// Selects a cell programmatically (for pre-selection from main map).
    /// If the cell is already selected (directly or via ancestor), this is a no-op.
    /// - Parameter cell: The cell to select
    func selectCell(_ cell: GridCell) {
        // Skip if already selected (directly or via ancestor)
        guard !isSelected(cell) else { return }

        // Remove any descendants (they'll be covered by this parent)
        removeDescendantsOf(cell)
        selectedCells.insert(cell)
    }

    /// Toggles selection using canonical download granularity.
    ///
    /// Download mode selection is fixed to the canonical offline unit
    /// (`MapConfig.grayscaleThreshold`, zoom 10), even if the user taps
    /// finer display cells.
    /// - Parameter cell: The tapped cell at any display zoom.
    func toggleDownloadCell(_ cell: GridCell) {
        toggleCell(canonicalDownloadCell(for: cell))
    }

    /// Selects a cell using canonical download granularity.
    ///
    /// Used for pre-selection from the main map so selection state matches
    /// the actual downloadable unit.
    /// - Parameter cell: The pre-selected cell at any display zoom.
    func selectDownloadCell(_ cell: GridCell) {
        selectCell(canonicalDownloadCell(for: cell))
    }

    // MARK: - Effective Selection

    /// Returns the zoom 13 cells that should be downloaded.
    /// This expands any parent cell selections to their leaf cells and deduplicates.
    var effectiveSelectedCells: Set<GridCell> {
        var leafCells = Set<GridCell>()

        for cell in selectedCells {
            if cell.zoom == GridCell.maximumDisplayZoom {
                // Already at leaf level
                leafCells.insert(cell)
            } else {
                // Expand to leaf cells
                let descendants = cell.allDescendants.filter { $0.zoom == GridCell.maximumDisplayZoom }
                leafCells.formUnion(descendants)
            }
        }

        return leafCells
    }

    /// Number of canonical download cells selected for download.
    var selectedCellCount: Int {
        canonicalDownloadCells.count
    }

    /// Returns canonical download cells at the minimum offline zoom level.
    ///
    /// The selection UI may operate at zoom 8-13, but downloads are normalized
    /// to the canonical offline unit (zoom 10). This ensures predictable region
    /// boundaries and avoids accidental neighbor coverage relative to selection.
    private var canonicalDownloadCells: Set<GridCell> {
        Set(effectiveSelectedCells.map(canonicalDownloadCell(for:)))
    }

    // MARK: - Size Estimation

    /// Calculates the total estimated download size for all selected cells.
    /// - Parameter style: The map style to use for estimation
    /// - Returns: Estimated size in bytes
    func totalEstimatedSize(style: MapStyle) -> Int64 {
        let cells = canonicalDownloadCells
        guard !cells.isEmpty else { return 0 }

        return cells.reduce(0) { total, cell in
            total + offlineManager.estimateSize(
                bounds: cell.bounds,
                style: style,
                maxZoom: Int(MapConfig.maxOfflineDownloadZoom)
            )
        }
    }

    // MARK: - Region Creation

    /// Creates OfflineRegion objects for download from the current selection.
    /// - Parameter style: The map style for the regions
    /// - Returns: Array of OfflineRegion objects ready for download
    func regionsToDownload(style: MapStyle) -> [OfflineRegion] {
        canonicalDownloadCells.map { cell in
            OfflineRegion(
                name: "Grid \(cell.displayName)",
                style: style,
                bounds: cell.bounds,
                minZoom: Int(MapConfig.grayscaleThreshold),
                maxZoom: Int(MapConfig.maxOfflineDownloadZoom),
                parentCellID: cell.minimumZoomAncestor.id
            )
        }
    }

    // MARK: - Private Helpers

    /// Checks if a cell is selected because one of its ancestors is selected.
    private func isSelectedViaAncestor(_ cell: GridCell) -> Bool {
        findSelectingAncestor(cell) != nil
    }

    /// Finds the ancestor that's causing this cell to be selected, if any.
    /// - Parameter cell: The cell to check
    /// - Returns: The first ancestor that is directly selected, or nil if none
    private func findSelectingAncestor(_ cell: GridCell) -> GridCell? {
        var current: GridCell? = cell.parent

        while let ancestor = current {
            if selectedCells.contains(ancestor) {
                return ancestor
            }
            current = ancestor.parent
        }

        return nil
    }

    /// Removes all descendants of a cell from the selection.
    private func removeDescendantsOf(_ cell: GridCell) {
        let descendants = cell.allDescendants
        for descendant in descendants {
            selectedCells.remove(descendant)
        }
    }

    /// Returns the canonical download cell for a selected leaf cell.
    ///
    /// The canonical cell is the ancestor at `MapConfig.grayscaleThreshold`
    /// (zoom 10), which is the fixed minimum zoom for offline downloads.
    /// - Parameter cell: A selected leaf cell (zoom 13).
    /// - Returns: The corresponding canonical zoom-10 cell.
    private func canonicalDownloadCell(for cell: GridCell) -> GridCell {
        let canonicalZoom = Int(MapConfig.grayscaleThreshold)
        var current = cell

        while current.zoom > canonicalZoom, let parent = current.parent {
            current = parent
        }

        return current
    }
}
