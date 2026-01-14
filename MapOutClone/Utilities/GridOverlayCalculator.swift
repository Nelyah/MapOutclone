import CoreLocation
import Foundation
import MapLibre

/// Pure logic service for calculating grid overlay state and geometry.
///
/// This service determines which grid cells are visible on screen
/// and which cells have been downloaded (should be shown as cutouts).
enum GridOverlayCalculator {
    // MARK: - Grid Cell Calculation

    /// Calculates render data for visible grid cells based on current map state.
    ///
    /// - Parameters:
    ///   - mapView: The map view to calculate positions from
    ///   - currentZoom: Current map zoom level
    ///   - downloadedRegions: All offline regions (will be filtered to complete ones)
    /// - Returns: Array of grid cell render data with screen positions and download status
    static func calculateVisibleGridCells(
        mapView: MLNMapView,
        currentZoom: Double,
        downloadedRegions: [OfflineRegion]
    ) -> [InteractiveGridOverlayView.GridCellRenderData] {
        // Determine grid zoom level based on map zoom
        let gridZoom = GridCell.displayGridZoom(forMapZoom: currentZoom)

        // Get visible bounds
        let visibleBounds = CoordinateBounds(mapView.visibleCoordinateBounds)

        // Get cells in visible bounds
        let cellProvider = GridCellProvider()
        let visibleCells = cellProvider.cellsInBounds(visibleBounds, zoom: gridZoom)

        // Convert cells to render data
        return visibleCells.compactMap { cell -> InteractiveGridOverlayView.GridCellRenderData? in
            convertCellToRenderData(
                cell: cell,
                mapView: mapView,
                currentZoom: currentZoom,
                downloadedRegions: downloadedRegions
            )
        }
    }

    /// Converts a grid cell to render data with screen coordinates.
    private static func convertCellToRenderData(
        cell: GridCell,
        mapView: MLNMapView,
        currentZoom: Double,
        downloadedRegions: [OfflineRegion]
    ) -> InteractiveGridOverlayView.GridCellRenderData? {
        let cellBounds = cell.bounds

        // Geographic corners: NW, NE, SE, SW
        let nwCoord = CLLocationCoordinate2D(
            latitude: cellBounds.northeast.latitude,
            longitude: cellBounds.southwest.longitude
        )
        let neCoord = CLLocationCoordinate2D(
            latitude: cellBounds.northeast.latitude,
            longitude: cellBounds.northeast.longitude
        )
        let seCoord = CLLocationCoordinate2D(
            latitude: cellBounds.southwest.latitude,
            longitude: cellBounds.northeast.longitude
        )
        let swCoord = CLLocationCoordinate2D(
            latitude: cellBounds.southwest.latitude,
            longitude: cellBounds.southwest.longitude
        )

        // Convert to screen points
        let nwScreen = mapView.convert(nwCoord, toPointTo: mapView)
        let neScreen = mapView.convert(neCoord, toPointTo: mapView)
        let seScreen = mapView.convert(seCoord, toPointTo: mapView)
        let swScreen = mapView.convert(swCoord, toPointTo: mapView)

        let screenCorners = [nwScreen, neScreen, seScreen, swScreen]

        // Calculate bounding box to skip very small cells
        let xCoords = screenCorners.map(\.x)
        let yCoords = screenCorners.map(\.y)
        let width = (xCoords.max() ?? 0) - (xCoords.min() ?? 0)
        let height = (yCoords.max() ?? 0) - (yCoords.min() ?? 0)

        // Skip cells that are too small to render meaningfully
        guard width > 10, height > 10 else { return nil }

        let isDownloaded = isCellDownloaded(
            cell: cell,
            currentZoom: currentZoom,
            downloadedRegions: downloadedRegions
        )

        return InteractiveGridOverlayView.GridCellRenderData(
            cell: cell,
            screenCorners: screenCorners,
            isDownloaded: isDownloaded
        )
    }

    // MARK: - Download Status

    /// Determines if a grid cell has been downloaded at the current zoom level.
    ///
    /// A cell is considered downloaded if there's a completed download region
    /// that contains the cell's center and covers the current zoom level.
    ///
    /// - Parameters:
    ///   - cell: The grid cell to check
    ///   - currentZoom: Current map zoom level
    ///   - downloadedRegions: All offline regions
    /// - Returns: True if the cell has been downloaded
    static func isCellDownloaded(
        cell: GridCell,
        currentZoom: Double,
        downloadedRegions: [OfflineRegion]
    ) -> Bool {
        let cellCenter = cell.bounds.center
        let zoomInt = Int(currentZoom)

        return downloadedRegions.contains { region in
            // Only consider complete downloads
            guard region.state == .complete else { return false }

            // Check if the download covers the current zoom level
            guard zoomInt >= region.minZoom && zoomInt <= region.maxZoom else { return false }

            // Check if the download contains the cell center
            return region.bounds.contains(cellCenter)
        }
    }

    /// Calculates cutout bounds for downloaded regions that intersect visible area.
    ///
    /// This returns the bounds of downloaded regions that should be "cut out"
    /// from the gray overlay, allowing the map tiles to show through.
    /// Cutouts are shown for all completed downloads regardless of the current zoom level,
    /// since a downloaded region represents available offline data.
    ///
    /// - Parameters:
    ///   - visibleBounds: The currently visible map bounds
    ///   - currentZoom: Current map zoom level (unused, kept for API compatibility)
    ///   - downloadedRegions: All offline regions
    /// - Returns: Array of bounds representing downloaded areas to cut out
    static func calculateCutoutRegions(
        visibleBounds: CoordinateBounds,
        currentZoom _: Double,
        downloadedRegions: [OfflineRegion]
    ) -> [CoordinateBounds] {
        return downloadedRegions
            .filter { region in
                // Only include complete downloads
                guard region.state == .complete else { return false }

                // Only include regions that intersect with visible bounds
                return visibleBounds.intersects(region.bounds)
            }
            .map(\.bounds)
    }
}
