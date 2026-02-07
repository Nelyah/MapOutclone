import MapLibre
import SwiftUI
import UIKit

/// A UIView that renders grid cells as an overlay on a map.
/// Takes cell data and selection state as input and draws the grid.
/// Supports rotated maps by drawing cells as quadrilaterals.
final class GridOverlayRenderer: UIView {
    // MARK: - Types

    /// Context needed for converting grid cells to render data.
    struct RenderContext {
        let mapView: MLNMapView
        let selectionManager: GridSelectionManager
        let offlineManager: OfflineManager
        let style: MapStyle
    }

    /// Data needed to render a single cell.
    struct CellRenderData {
        let cell: GridCell
        /// Four corner points in screen coordinates: [NW, NE, SE, SW]
        let screenCorners: [CGPoint]
        let isSelected: Bool
        let estimatedSize: Int64
        /// Depth level: 0 = primary grid, 1 = first preview level, 2 = second preview level, etc.
        let depth: Int

        /// Bounding box of the quadrilateral for quick culling.
        var boundingBox: CGRect {
            guard !screenCorners.isEmpty else { return .zero }
            let xCoords = screenCorners.map(\.x)
            let yCoords = screenCorners.map(\.y)
            let minX = xCoords.min() ?? 0
            let maxX = xCoords.max() ?? 0
            let minY = yCoords.min() ?? 0
            let maxY = yCoords.max() ?? 0
            return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        }

        /// Center point of the quadrilateral.
        var center: CGPoint {
            guard !screenCorners.isEmpty else { return .zero }
            let sumX = screenCorners.reduce(0) { $0 + $1.x }
            let sumY = screenCorners.reduce(0) { $0 + $1.y }
            return CGPoint(x: sumX / CGFloat(screenCorners.count), y: sumY / CGFloat(screenCorners.count))
        }
    }

    // MARK: - Properties

    /// Cells to render.
    var cellsToRender: [CellRenderData] = [] {
        didSet {
            setNeedsDisplay()
        }
    }

    /// Whether to show size labels on cells.
    var showSizeLabels = false

    // MARK: - Colors

    private let unselectedBorderColor = UIColor.systemGray.withAlphaComponent(0.6)
    private let unselectedFillColor = UIColor.systemGray.withAlphaComponent(0.1)
    private let selectedBorderColor = UIColor.systemBlue
    private let selectedFillColor = UIColor.systemBlue.withAlphaComponent(0.3)
    private let previewBorderColor = UIColor.systemGray.withAlphaComponent(0.5)
    private let textColor = UIColor.label
    private let textBackgroundColor = UIColor.systemBackground.withAlphaComponent(0.8)

    // MARK: - Initialization

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupView() {
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
    }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }

        // Sort cells so primary cells (depth=0) are drawn first, then preview cells on top
        // This ensures preview lines are visible over the primary cell fills
        let sortedCells = cellsToRender.sorted { $0.depth < $1.depth }

        for cellData in sortedCells {
            drawCell(cellData, in: context, clippedTo: rect)
        }
    }

    private func drawCell(_ cellData: CellRenderData, in context: CGContext, clippedTo clipRect: CGRect) {
        let corners = cellData.screenCorners
        guard corners.count == 4 else { return }

        // Skip cells outside the visible area
        guard cellData.boundingBox.intersects(clipRect) else { return }

        // Calculate opacity based on depth (preview levels are more transparent)
        let depthOpacity = depthOpacityMultiplier(for: cellData.depth)

        // Preview cells (depth > 0) only show borders, no fill
        let isPreview = cellData.depth > 0

        // Choose colors based on selection state and depth
        let fillColor: UIColor
        let borderColor: UIColor
        let borderWidth: CGFloat

        if isPreview {
            // Preview cells: thin dashed lines, no fill
            fillColor = .clear
            borderColor = previewBorderColor
            borderWidth = 1
        } else if cellData.isSelected {
            fillColor = selectedFillColor
            borderColor = selectedBorderColor
            borderWidth = 3
        } else {
            fillColor = unselectedFillColor
            borderColor = unselectedBorderColor
            borderWidth = 1
        }

        // Create path for quadrilateral
        let path = CGMutablePath()
        path.move(to: corners[0])
        path.addLine(to: corners[1])
        path.addLine(to: corners[2])
        path.addLine(to: corners[3])
        path.closeSubpath()

        // Draw fill (only for primary cells)
        if !isPreview {
            context.setFillColor(fillColor.cgColor)
            context.addPath(path)
            context.fillPath()
        }

        // Draw border
        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(borderWidth)

        // Use dashed lines for preview cells
        if isPreview {
            context.setLineDash(phase: 0, lengths: [4, 4])
        } else {
            context.setLineDash(phase: 0, lengths: [])
        }

        context.addPath(path)
        context.strokePath()

        // Reset line dash
        context.setLineDash(phase: 0, lengths: [])

        // Draw size label only for primary cells if enabled and cell is large enough
        let bbox = cellData.boundingBox
        if !isPreview, showSizeLabels, bbox.width > 60, bbox.height > 40 {
            drawSizeLabel(cellData.estimatedSize, at: cellData.center, isSelected: cellData.isSelected)
        }
    }

    /// Returns opacity multiplier for a given depth level.
    /// Depth 0 = 1.0 (primary), depth 1 = 0.6, depth 2 = 0.3
    private func depthOpacityMultiplier(for depth: Int) -> CGFloat {
        switch depth {
        case 0: 1.0
        case 1: 0.6
        case 2: 0.3
        default: 0.2
        }
    }

    private func drawSizeLabel(_ sizeBytes: Int64, at center: CGPoint, isSelected: Bool) {
        let sizeString = sizeBytes.formattedFileSize

        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: isSelected ? UIColor.systemBlue : textColor,
        ]

        let textSize = sizeString.size(withAttributes: attributes)
        let padding: CGFloat = 4
        let backgroundRect = CGRect(
            x: center.x - textSize.width / 2 - padding,
            y: center.y - textSize.height / 2 - padding / 2,
            width: textSize.width + padding * 2,
            height: textSize.height + padding
        )

        // Draw background
        textBackgroundColor.setFill()
        UIBezierPath(roundedRect: backgroundRect, cornerRadius: 4).fill()

        // Draw text
        let textRect = CGRect(
            x: center.x - textSize.width / 2,
            y: center.y - textSize.height / 2,
            width: textSize.width,
            height: textSize.height
        )
        sizeString.draw(in: textRect, withAttributes: attributes)
    }
}

// MARK: - Grid Calculation Helper

extension GridOverlayRenderer {
    /// Calculates render data for visible cells based on map state.
    /// Properly handles rotated maps by converting all 4 corners.
    /// - Parameters:
    ///   - mapView: The map view to calculate positions from
    ///   - selectionManager: The selection manager for state
    ///   - cellProvider: Provider for cell calculations
    ///   - style: Map style for size estimation
    ///   - offlineManager: For size estimation
    ///   - fixedGridZoom: Optional fixed grid zoom override.
    ///   - showPreviewLevels: Whether to render preview cells at the next zoom level.
    /// - Returns: Array of cell render data
    static func calculateRenderData(
        for mapView: MLNMapView,
        selectionManager: GridSelectionManager,
        cellProvider: GridCellProviding,
        style: MapStyle,
        offlineManager: OfflineManager,
        fixedGridZoom: Int? = nil,
        showPreviewLevels: Bool = true
    ) -> [CellRenderData] {
        // Determine grid zoom level based on map zoom
        let gridZoom = fixedGridZoom ?? cellProvider.displayGridZoom(forMapZoom: mapView.zoomLevel)

        // Get visible bounds
        let visibleBounds = mapView.visibleCoordinateBounds
        let coordinateBounds = CoordinateBounds(
            southwest: visibleBounds.sw,
            northeast: visibleBounds.ne
        )

        var renderData: [CellRenderData] = []

        // Create context for cell conversion
        let renderContext = RenderContext(
            mapView: mapView,
            selectionManager: selectionManager,
            offlineManager: offlineManager,
            style: style
        )

        // Get primary cells at current display zoom level
        let primaryCells = cellProvider.cellsInBounds(coordinateBounds, zoom: gridZoom)
        renderData.append(contentsOf: convertCellsToRenderData(
            cells: primaryCells,
            context: renderContext,
            depth: 0
        ))

        // Add preview cells at next zoom level (if not at max zoom)
        if showPreviewLevels, gridZoom < GridCell.maximumDisplayZoom {
            let previewZoom = gridZoom + 1
            let previewCells = cellProvider.cellsInBounds(coordinateBounds, zoom: previewZoom)
            renderData.append(contentsOf: convertCellsToRenderData(
                cells: previewCells,
                context: renderContext,
                depth: 1
            ))
        }

        // Add selected cells at their actual zoom level (for when zoomed out)
        // This ensures selected cells are visible even when viewing larger grid cells
        let selectedCellsAtHigherZoom = selectionManager.selectedCells.filter { $0.zoom > gridZoom }
        if !selectedCellsAtHigherZoom.isEmpty {
            // Filter to only cells visible in current bounds
            let visibleSelectedCells = selectedCellsAtHigherZoom.filter { cell in
                coordinateBounds.intersects(cell.bounds)
            }
            renderData.append(contentsOf: convertCellsToRenderData(
                cells: Array(visibleSelectedCells),
                context: renderContext,
                depth: 0 // Render as primary (selected) cells, not preview
            ))
        }

        return renderData
    }

    /// Converts grid cells to render data.
    private static func convertCellsToRenderData(
        cells: [GridCell],
        context: RenderContext,
        depth: Int
    ) -> [CellRenderData] {
        // For preview cells, use smaller minimum size threshold
        let minSize: CGFloat = depth > 0 ? 20 : 10

        return cells.compactMap { cell -> CellRenderData? in
            // Convert all 4 corners of cell bounds to screen coordinates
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
            let nwScreen = context.mapView.convert(nwCoord, toPointTo: context.mapView)
            let neScreen = context.mapView.convert(neCoord, toPointTo: context.mapView)
            let seScreen = context.mapView.convert(seCoord, toPointTo: context.mapView)
            let swScreen = context.mapView.convert(swCoord, toPointTo: context.mapView)

            let screenCorners = [nwScreen, neScreen, seScreen, swScreen]

            // Calculate bounding box to skip very small cells
            let xCoords = screenCorners.map(\.x)
            let yCoords = screenCorners.map(\.y)
            let width = (xCoords.max() ?? 0) - (xCoords.min() ?? 0)
            let height = (yCoords.max() ?? 0) - (yCoords.min() ?? 0)

            guard width > minSize, height > minSize else { return nil }

            let isSelected = context.selectionManager.isSelected(cell)

            // Only calculate size for primary cells
            let estimatedSize: Int64 = if depth == 0 {
                context.offlineManager.estimateSize(
                    bounds: cellBounds,
                    style: context.style,
                    maxZoom: Int(MapConfig.maxOfflineDownloadZoom)
                )
            } else {
                0
            }

            return CellRenderData(
                cell: cell,
                screenCorners: screenCorners,
                isSelected: isSelected,
                estimatedSize: estimatedSize,
                depth: depth
            )
        }
    }
}
