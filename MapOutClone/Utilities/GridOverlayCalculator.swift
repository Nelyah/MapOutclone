import CoreLocation
import Foundation
import MapLibre

/// MapLibre adapter for calculating grid overlay screen positions.
///
/// This adapter handles the MapLibre-specific coordinate conversion needed
/// to display grid cells on screen. Pure business logic (download status,
/// cutout calculation) is delegated to `GrayscaleOverlayService` in the Domain layer.
///
/// - Note: For pure logic without MapLibre dependencies, see `GrayscaleOverlayService`.
enum GridOverlayCalculator {
    /// Returns the grid zoom used for grayscale overlay cells.
    ///
    /// The grayscale overlay should align with the canonical offline download unit,
    /// so it is fixed to `MapConfig.grayscaleThreshold` (zoom 10).
    /// - Returns: Overlay grid zoom level.
    static func overlayGridZoomLevel() -> Int {
        Int(MapConfig.grayscaleThreshold)
    }

    // MARK: - Grid Cell Calculation

    /// Calculates render data for visible grid cells based on current map state.
    ///
    /// - Parameters:
    ///   - mapView: The map view to calculate positions from
    ///   - currentZoom: Current map zoom level
    ///   - downloadedRegions: All offline regions (will be filtered to complete ones)
    ///   - style: Optional style filter. When provided, only matching style regions are considered downloaded.
    /// - Returns: Array of grid cell render data with screen positions and download status
    static func calculateVisibleGridCells(
        mapView: MLNMapView,
        currentZoom: Double,
        downloadedRegions: [OfflineRegion],
        style: MapStyle? = nil
    ) -> [InteractiveGridOverlayView.GridCellRenderData] {
        // Keep grayscale cells aligned with canonical download granularity.
        let gridZoom = overlayGridZoomLevel()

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
                downloadedRegions: downloadedRegions,
                style: style
            )
        }
    }

    /// Converts a grid cell to render data with screen coordinates.
    private static func convertCellToRenderData(
        cell: GridCell,
        mapView: MLNMapView,
        currentZoom: Double,
        downloadedRegions: [OfflineRegion],
        style: MapStyle?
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
            downloadedRegions: downloadedRegions,
            style: style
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
    /// Delegates to GrayscaleOverlayService to avoid duplicating download check logic.
    ///
    /// - Parameters:
    ///   - cell: The grid cell to check
    ///   - currentZoom: Current map zoom level
    ///   - downloadedRegions: All offline regions
    ///   - style: Optional style filter. When provided, only matching style regions are considered downloaded.
    /// - Returns: True if the cell has been downloaded
    static func isCellDownloaded(
        cell: GridCell,
        currentZoom: Double,
        downloadedRegions: [OfflineRegion],
        style: MapStyle? = nil
    ) -> Bool {
        let cellCenter = cell.bounds.center
        let coordinate = CoordinateBounds.Coordinate(
            latitude: cellCenter.latitude,
            longitude: cellCenter.longitude
        )
        return GrayscaleOverlayService.hasOfflineData(
            at: coordinate,
            currentZoom: currentZoom,
            downloadedRegions: downloadedRegions,
            style: style
        )
    }

    /// Calculates cutout bounds for downloaded regions that intersect visible area.
    ///
    /// Delegates to GrayscaleOverlayService to avoid duplicating cutout logic.
    ///
    /// - Parameters:
    ///   - visibleBounds: The currently visible map bounds
    ///   - currentZoom: Current map zoom level (unused, kept for API compatibility)
    ///   - downloadedRegions: All offline regions
    ///   - style: Optional style filter. When provided, only matching style regions are considered cutouts.
    /// - Returns: Array of bounds representing downloaded areas to cut out
    static func calculateCutoutRegions(
        visibleBounds: CoordinateBounds,
        currentZoom: Double,
        downloadedRegions: [OfflineRegion],
        style: MapStyle? = nil
    ) -> [CoordinateBounds] {
        GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: currentZoom,
            downloadedRegions: downloadedRegions,
            style: style
        )
    }
}
