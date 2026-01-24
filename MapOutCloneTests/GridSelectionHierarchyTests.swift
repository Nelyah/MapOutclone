import CoreLocation
import Foundation
import Testing

@testable import MapOutClone

/// Tests for hierarchical selection behavior across zoom levels.
/// Verifies that selecting a parent cell makes descendants appear selected.
@Suite("Grid Selection Hierarchy Tests")
struct GridSelectionHierarchyTests {
    // MARK: - Test Setup

    /// Creates a test manager with a mock offline manager.
    private func createManager() -> GridSelectionManager {
        GridSelectionManager(offlineManager: MockOfflineManager())
    }

    // MARK: - Coordinate-Based Selection Tests (mirrors app behavior)

    @Test("Cell selected at zoom 8 shows as selected when viewed at zoom 9")
    func cellSelectedAtZoom8ShowsAsSelectedAtZoom9() {
        let manager = createManager()

        // Simulate user selecting at zoom 8 (XL grid)
        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.0)
        let zoom8Cell = GridCell.from(coordinate: coordinate, zoom: 8)
        manager.toggleCell(zoom8Cell)

        // Now simulate viewing at zoom 9 (L grid) - same coordinate
        let zoom9Cell = GridCell.from(coordinate: coordinate, zoom: 9)

        // The zoom 9 cell should be selected because its parent (zoom 8) is selected
        #expect(manager.isSelected(zoom9Cell), "Zoom 9 cell should be selected via ancestor")

        // Verify the parent relationship is correct
        #expect(zoom9Cell.parent == zoom8Cell, "Zoom 9 cell's parent should be the zoom 8 cell")
    }

    @Test("Cell selected at zoom 8 shows as selected when viewed at zoom 13")
    func cellSelectedAtZoom8ShowsAsSelectedAtZoom13() {
        let manager = createManager()

        // Simulate user selecting at zoom 8 (XL grid)
        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.0)
        let zoom8Cell = GridCell.from(coordinate: coordinate, zoom: 8)
        manager.toggleCell(zoom8Cell)

        // Now simulate viewing at zoom 13 (XXS grid) - same coordinate
        let zoom13Cell = GridCell.from(coordinate: coordinate, zoom: 13)

        // The zoom 13 cell should be selected because its ancestor (zoom 8) is selected
        #expect(manager.isSelected(zoom13Cell), "Zoom 13 cell should be selected via ancestor")
    }

    @Test("Parent relationship is consistent with GridCell.from")
    func parentRelationshipIsConsistentWithFrom() {
        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.0)

        let zoom8Cell = GridCell.from(coordinate: coordinate, zoom: 8)
        let zoom9Cell = GridCell.from(coordinate: coordinate, zoom: 9)
        let zoom10Cell = GridCell.from(coordinate: coordinate, zoom: 10)

        // Verify the parent chain
        #expect(zoom9Cell.parent == zoom8Cell)
        #expect(zoom10Cell.parent?.parent == zoom8Cell)
    }

    @Test("Cells from cellsInBounds have correct parent relationship")
    func cellsFromCellsInBoundsHaveCorrectParentRelationship() {
        let manager = createManager()
        let cellProvider = GridCellProvider()

        // Define bounds (Switzerland area)
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 6.5),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 7.5)
        )

        // Get zoom 8 cells and select one
        let zoom8Cells = cellProvider.cellsInBounds(bounds, zoom: 8)
        guard let selectedCell = zoom8Cells.first else {
            Issue.record("No zoom 8 cells found")
            return
        }
        manager.toggleCell(selectedCell)

        // Get zoom 9 cells in the same bounds
        let zoom9Cells = cellProvider.cellsInBounds(bounds, zoom: 9)

        // Find zoom 9 cells that are children of the selected zoom 8 cell
        let childrenOfSelected = zoom9Cells.filter { $0.parent == selectedCell }

        #expect(!childrenOfSelected.isEmpty, "Should have zoom 9 children")

        // All children should be marked as selected
        for childCell in childrenOfSelected {
            #expect(manager.isSelected(childCell), "Child should be selected via parent")
        }
    }
}

// MARK: - Mock OfflineManager

/// Mock implementation of OfflineManaging for testing.
final class MockOfflineManager: OfflineManaging {
    var regions: [OfflineRegion] = []
    var fixedSizeEstimate: Int64 = 5_000_000
    var activeDownloadCount: Int = 0
    var combinedProgress: Double = 0
    var totalDownloadedBytes: Int64 = 0
    var totalDownloadedSize: Int64 = 0
    var isDownloadModeEnabled: Bool = false

    func estimateSize(bounds _: CoordinateBounds, style _: MapStyle, maxZoom _: Int) -> Int64 {
        fixedSizeEstimate
    }

    func downloadRegion(_: OfflineRegion) async throws {}
    func deleteRegion(_: OfflineRegion) async throws {}
    func deleteAllRegions() async throws {}
    func pauseDownload(_: OfflineRegion) {}
    func resumeDownload(_: OfflineRegion) {}

    func isRegionDownloaded(
        at _: CLLocationCoordinate2D,
        zoom _: Int,
        style _: MapStyle
    ) -> Bool { false }

    func regionsContaining(
        coordinate _: CLLocationCoordinate2D,
        style _: MapStyle
    ) -> [OfflineRegion] { [] }

    // MARK: - Retry Mechanism

    @discardableResult
    func retryTrailDownload(for _: OfflineRegion) async -> Bool { false }

    func retryAllMissingTrailDownloads() async -> Int { 0 }

    func retryFailedDownload(_: OfflineRegion) async throws {}
}
