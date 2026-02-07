import CoreLocation
import Foundation
import Testing

/// Tests for GridSelectionManager - the selection state management for grid-based downloads.
/// Following TDD: these tests are written before the implementation.
@Suite("GridSelectionManager Tests")
@MainActor
struct GridSelectionManagerTests {
    // MARK: - Test Setup

    /// Creates a test manager with a mock offline manager.
    private func createManager() -> GridSelectionManager {
        GridSelectionManager(offlineManager: MockOfflineManager())
    }

    // MARK: - Basic Selection Tests

    @Test("Initially has no selected cells")
    func initiallyHasNoSelectedCells() {
        let manager = createManager()

        #expect(manager.selectedCells.isEmpty)
    }

    @Test("Toggling a cell adds it to selection")
    func togglingACellAddsItToSelection() {
        let manager = createManager()
        let cell = GridCell(tileX: 1064, tileY: 720, zoom: 13)

        manager.toggleCell(cell)

        #expect(manager.selectedCells.contains(cell))
    }

    @Test("Toggling same cell twice removes it from selection")
    func togglingSameCellTwiceRemovesIt() {
        let manager = createManager()
        let cell = GridCell(tileX: 1064, tileY: 720, zoom: 13)

        manager.toggleCell(cell)
        manager.toggleCell(cell)

        #expect(!manager.selectedCells.contains(cell))
    }

    @Test("Can select multiple cells")
    func canSelectMultipleCells() {
        let manager = createManager()
        let cell1 = GridCell(tileX: 1064, tileY: 720, zoom: 13)
        let cell2 = GridCell(tileX: 1065, tileY: 720, zoom: 13)

        manager.toggleCell(cell1)
        manager.toggleCell(cell2)

        #expect(manager.selectedCells.count == 2)
        #expect(manager.selectedCells.contains(cell1))
        #expect(manager.selectedCells.contains(cell2))
    }

    @Test("Clear selection removes all cells")
    func clearSelectionRemovesAllCells() {
        let manager = createManager()
        let cell1 = GridCell(tileX: 1064, tileY: 720, zoom: 13)
        let cell2 = GridCell(tileX: 1065, tileY: 720, zoom: 13)

        manager.toggleCell(cell1)
        manager.toggleCell(cell2)
        manager.clearSelection()

        #expect(manager.selectedCells.isEmpty)
    }

    // MARK: - Hierarchical Selection Tests

    @Test("Selecting zoom 8 cell makes all descendants selected")
    func selectingZoom8CellSelectsDescendants() {
        let manager = createManager()
        let parentCell = GridCell(tileX: 133, tileY: 90, zoom: 8)

        manager.toggleCell(parentCell)

        // A zoom 9 child should be considered selected
        let childCell = GridCell(tileX: 266, tileY: 180, zoom: 9)
        #expect(manager.isSelected(childCell))

        // A zoom 13 descendant should also be considered selected
        let descendantCell = GridCell(tileX: 4256, tileY: 2880, zoom: 13)
        #expect(manager.isSelected(descendantCell))
    }

    @Test("Selecting zoom 12 cell makes zoom 13 children selected")
    func selectingZoom12CellSelectsChildren() {
        let manager = createManager()
        let parentCell = GridCell(tileX: 2128, tileY: 1440, zoom: 12)

        manager.toggleCell(parentCell)

        // A zoom 13 child should be considered selected
        let childCell = GridCell(tileX: 4256, tileY: 2880, zoom: 13)
        #expect(manager.isSelected(childCell))
    }

    @Test("Deselecting parent deselects all descendants")
    func deselectingParentDeselectsDescendants() {
        let manager = createManager()
        let parentCell = GridCell(tileX: 133, tileY: 90, zoom: 8)

        manager.toggleCell(parentCell) // Select
        manager.toggleCell(parentCell) // Deselect

        let childCell = GridCell(tileX: 266, tileY: 180, zoom: 9)
        #expect(!manager.isSelected(childCell))
    }

    @Test("Can select subset of larger cell")
    func canSelectSubsetOfLargerCell() {
        let manager = createManager()

        // Select only 2 of 4 children of a zoom 8 cell
        let child1 = GridCell(tileX: 266, tileY: 180, zoom: 9)
        let child2 = GridCell(tileX: 267, tileY: 180, zoom: 9)
        let child3 = GridCell(tileX: 266, tileY: 181, zoom: 9)

        manager.toggleCell(child1)
        manager.toggleCell(child2)

        #expect(manager.isSelected(child1))
        #expect(manager.isSelected(child2))
        #expect(!manager.isSelected(child3))
    }

    @Test("Can deselect child when parent is selected (punch a hole)")
    func canDeselectChildWhenParentIsSelected() {
        let manager = createManager()
        let parentCell = GridCell(tileX: 133, tileY: 90, zoom: 8)
        // One of the four direct children of the parent
        let childToDeselect = GridCell(tileX: 266, tileY: 180, zoom: 9)
        // Siblings of the child (other three children of the parent)
        let sibling1 = GridCell(tileX: 267, tileY: 180, zoom: 9)
        let sibling2 = GridCell(tileX: 266, tileY: 181, zoom: 9)
        let sibling3 = GridCell(tileX: 267, tileY: 181, zoom: 9)

        // Select the parent
        manager.toggleCell(parentCell)
        #expect(manager.isSelected(childToDeselect), "Child should be selected via parent")

        // Now deselect the child - this should "punch a hole"
        manager.toggleCell(childToDeselect)

        // The child should now be deselected
        #expect(!manager.isSelected(childToDeselect), "Deselected child should not be selected")

        // The parent should no longer be directly selected
        #expect(!manager.selectedCells.contains(parentCell), "Parent should be removed from direct selection")

        // But the siblings should still be selected
        #expect(manager.isSelected(sibling1), "Sibling 1 should still be selected")
        #expect(manager.isSelected(sibling2), "Sibling 2 should still be selected")
        #expect(manager.isSelected(sibling3), "Sibling 3 should still be selected")
    }

    @Test("Deselecting child at deeper zoom level punches hole correctly")
    func deselectingChildAtDeeperZoomPunchesHoleCorrectly() {
        let manager = createManager()
        let zoom8Cell = GridCell(tileX: 133, tileY: 90, zoom: 8)

        // Select the zoom 8 parent
        manager.toggleCell(zoom8Cell)

        // Now deselect a zoom 10 cell (grandchild)
        let zoom10CellToDeselect = GridCell(tileX: 532, tileY: 360, zoom: 10)
        manager.toggleCell(zoom10CellToDeselect)

        // The zoom 10 cell should be deselected
        #expect(!manager.isSelected(zoom10CellToDeselect), "Deselected zoom 10 cell should not be selected")

        // Siblings at zoom 10 should still be selected
        let zoom10Sibling = GridCell(tileX: 533, tileY: 360, zoom: 10)
        #expect(manager.isSelected(zoom10Sibling), "Sibling zoom 10 cell should still be selected")
    }

    // MARK: - isSelected Tests

    @Test("isSelected returns false for unselected cell")
    func isSelectedReturnsFalseForUnselectedCell() {
        let manager = createManager()
        let cell = GridCell(tileX: 1064, tileY: 720, zoom: 13)

        #expect(!manager.isSelected(cell))
    }

    @Test("isSelected returns true for directly selected cell")
    func isSelectedReturnsTrueForDirectlySelectedCell() {
        let manager = createManager()
        let cell = GridCell(tileX: 1064, tileY: 720, zoom: 13)

        manager.toggleCell(cell)

        #expect(manager.isSelected(cell))
    }

    @Test("isSelected returns true if ancestor is selected")
    func isSelectedReturnsTrueIfAncestorIsSelected() {
        let manager = createManager()
        let parentCell = GridCell(tileX: 133, tileY: 90, zoom: 8)
        let childCell = GridCell(tileX: 4256, tileY: 2880, zoom: 13)

        manager.toggleCell(parentCell)

        #expect(manager.isSelected(childCell))
    }

    // MARK: - Effective Selection Tests

    @Test("Effective selected cells returns leaf cells for download")
    func effectiveSelectedCellsReturnsLeafCells() {
        let manager = createManager()
        let parentCell = GridCell(tileX: 2128, tileY: 1440, zoom: 12)

        manager.toggleCell(parentCell)

        let effectiveCells = manager.effectiveSelectedCells

        // Should have 4 zoom 13 cells (direct children)
        #expect(effectiveCells.count == 4)
        #expect(effectiveCells.allSatisfy { $0.zoom == 13 })
    }

    @Test("Effective selected cells handles mixed selection")
    func effectiveSelectedCellsHandlesMixedSelection() {
        let manager = createManager()

        // Select one zoom 12 cell and one zoom 13 cell
        let zoom12Cell = GridCell(tileX: 2128, tileY: 1440, zoom: 12)
        let zoom13Cell = GridCell(tileX: 4800, tileY: 3200, zoom: 13)

        manager.toggleCell(zoom12Cell)
        manager.toggleCell(zoom13Cell)

        let effectiveCells = manager.effectiveSelectedCells

        // Should have 4 cells from zoom12Cell + 1 from zoom13Cell = 5
        #expect(effectiveCells.count == 5)
        #expect(effectiveCells.allSatisfy { $0.zoom == 13 })
    }

    @Test("Toggling child of selected parent punches a hole in effective selection")
    func togglingChildOfSelectedParentPunchesHole() {
        let manager = createManager()

        // Select a parent cell (zoom 12 has 4 children at zoom 13)
        let parentCell = GridCell(tileX: 2128, tileY: 1440, zoom: 12)
        let childCell = GridCell(tileX: 4256, tileY: 2880, zoom: 13)

        manager.toggleCell(parentCell)
        manager.toggleCell(childCell) // "Punch a hole" - deselect this child

        let effectiveCells = manager.effectiveSelectedCells

        // Should have only 3 cells (siblings of childCell, not childCell itself)
        #expect(effectiveCells.count == 3)
        #expect(!effectiveCells.contains(childCell), "The toggled child should not be selected")
    }

    // MARK: - Size Estimation Tests

    @Test("Total estimated size is zero when nothing selected")
    func totalEstimatedSizeIsZeroWhenNothingSelected() {
        let manager = createManager()

        let size = manager.totalEstimatedSize(style: .standard)

        #expect(size == 0)
    }

    @Test("Total estimated size aggregates canonical download cells")
    func totalEstimatedSizeAggregatesCanonicalDownloadCells() {
        let mockManager = MockOfflineManager()
        mockManager.fixedSizeEstimate = 1_000_000 // 1MB per cell

        let manager = GridSelectionManager(offlineManager: mockManager)
        let cell1 = GridCell(tileX: 1064, tileY: 720, zoom: 13)
        let cell2 = GridCell(tileX: 1072, tileY: 720, zoom: 13) // Different zoom-10 ancestor

        manager.toggleCell(cell1)
        manager.toggleCell(cell2)

        let size = manager.totalEstimatedSize(style: .standard)

        #expect(size == 2_000_000, "Two cells at 1MB each should be 2MB")
    }

    // MARK: - Region Creation Tests

    @Test("Creates OfflineRegion for each canonical download cell")
    func createsOfflineRegionForEachCanonicalDownloadCell() {
        let manager = createManager()
        let cell1 = GridCell(tileX: 1064, tileY: 720, zoom: 13)
        let cell2 = GridCell(tileX: 1072, tileY: 720, zoom: 13) // Different zoom-10 ancestor

        manager.toggleCell(cell1)
        manager.toggleCell(cell2)

        let regions = manager.regionsToDownload(style: .standard)

        #expect(regions.count == 2)
    }

    @Test("Created regions use canonical zoom-10 bounds")
    func createdRegionsUseCanonicalZoomTenBounds() {
        let manager = createManager()
        let cell = GridCell(tileX: 1064, tileY: 720, zoom: 13)

        manager.toggleCell(cell)

        let regions = manager.regionsToDownload(style: .standard)
        let canonicalCell = GridCell(tileX: 133, tileY: 90, zoom: 10)

        #expect(regions.first?.bounds == canonicalCell.bounds)
    }

    @Test("Multiple leaf cells in same canonical zoom-10 area create one region")
    func multipleLeafCellsInSameCanonicalAreaCreateOneRegion() {
        let manager = createManager()
        let cell1 = GridCell(tileX: 1064, tileY: 720, zoom: 13)
        let cell2 = GridCell(tileX: 1065, tileY: 720, zoom: 13) // Same zoom-10 ancestor as cell1

        manager.toggleCell(cell1)
        manager.toggleCell(cell2)

        let regions = manager.regionsToDownload(style: .standard)

        #expect(regions.count == 1)
    }

    @Test("selectedCellCount uses canonical zoom-10 download cells")
    func selectedCellCountUsesCanonicalZoomTenCells() {
        let manager = createManager()
        let cell1 = GridCell(tileX: 1064, tileY: 720, zoom: 13)
        let cell2 = GridCell(tileX: 1065, tileY: 720, zoom: 13) // Same zoom-10 ancestor

        manager.toggleCell(cell1)
        manager.toggleCell(cell2)

        #expect(manager.selectedCellCount == 1)
    }

    @Test("toggleDownloadCell selects canonical zoom-10 cell")
    func toggleDownloadCellSelectsCanonicalZoomTenCell() {
        let manager = createManager()
        let fineCell = GridCell(tileX: 1064, tileY: 720, zoom: 13)
        let canonicalCell = GridCell(tileX: 133, tileY: 90, zoom: 10)

        manager.toggleDownloadCell(fineCell)

        #expect(manager.selectedCells.contains(canonicalCell))
        #expect(!manager.selectedCells.contains(fineCell))
    }

    @Test("selectDownloadCell stores canonical zoom-10 selection")
    func selectDownloadCellStoresCanonicalZoomTenSelection() {
        let manager = createManager()
        let fineCell = GridCell(tileX: 1065, tileY: 720, zoom: 13)
        let canonicalCell = GridCell(tileX: 133, tileY: 90, zoom: 10)

        manager.selectDownloadCell(fineCell)

        #expect(manager.selectedCells.contains(canonicalCell))
        #expect(!manager.selectedCells.contains(fineCell))
    }

    @Test("Created regions have parentCellID set")
    func createdRegionsHaveParentCellID() {
        let manager = createManager()
        let cell = GridCell(tileX: 1064, tileY: 720, zoom: 13)

        manager.toggleCell(cell)

        let regions = manager.regionsToDownload(style: .standard)

        #expect(regions.first?.parentCellID != nil)
        #expect(regions.first?.parentCellID == cell.minimumZoomAncestor.id)
    }

    @Test("Created regions have minZoom set to grayscale threshold")
    func createdRegionsHaveMinZoomSetToGrayscaleThreshold() {
        // Regression test: minZoom must match grayscaleThreshold so downloads
        // start where online tiles become grayscale
        let manager = createManager()
        let cell = GridCell(tileX: 1064, tileY: 720, zoom: 13)

        manager.toggleCell(cell)

        let regions = manager.regionsToDownload(style: .standard)

        #expect(regions.first?.minZoom == Int(MapConfig.grayscaleThreshold))
    }

    @Test("Created regions have maxZoom set to max offline download zoom")
    func createdRegionsHaveMaxZoomSetToMaxOfflineDownloadZoom() {
        let manager = createManager()
        let cell = GridCell(tileX: 1064, tileY: 720, zoom: 13)

        manager.toggleCell(cell)

        let regions = manager.regionsToDownload(style: .standard)

        #expect(regions.first?.maxZoom == Int(MapConfig.maxOfflineDownloadZoom))
    }

    @Test("Created regions have correct style")
    func createdRegionsHaveCorrectStyle() {
        let manager = createManager()
        let cell = GridCell(tileX: 1064, tileY: 720, zoom: 13)

        manager.toggleCell(cell)

        let standardRegions = manager.regionsToDownload(style: .standard)
        let terrainRegions = manager.regionsToDownload(style: .terrain)

        #expect(standardRegions.first?.style == .standard)
        #expect(terrainRegions.first?.style == .terrain)
    }
}
