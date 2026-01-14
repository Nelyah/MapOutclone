import CoreLocation
import MapLibre
import UIKit

/// An interactive UIView overlay that displays a gray grid over non-downloaded map areas.
///
/// This view renders:
/// - An opaque gray background over non-downloaded areas
/// - Transparent cutouts for downloaded regions (map shows through)
/// - White grid lines separating cells
/// - Download icons centered in each non-downloaded cell
///
/// Users can tap on gray cells to trigger download mode for that area.
final class InteractiveGridOverlayView: UIView {
    // MARK: - Types

    /// Data needed to render a single grid cell.
    struct GridCellRenderData {
        let cell: GridCell
        /// Four corner points in screen coordinates: [NW, NE, SE, SW]
        let screenCorners: [CGPoint]
        /// Whether this cell has been downloaded.
        let isDownloaded: Bool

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

    /// The map view used for coordinate conversion.
    weak var mapView: MLNMapView?

    /// Grid cells to render with their screen positions.
    var gridCells: [GridCellRenderData] = [] {
        didSet {
            setNeedsDisplay()
        }
    }

    /// Regions that should be "cut out" (shown in full color) - downloaded areas.
    var cutoutBounds: [CoordinateBounds] = [] {
        didSet {
            updateCutoutRegions()
        }
    }

    /// Callback when a non-downloaded cell is tapped.
    var onCellTapped: ((GridCell) -> Void)?

    /// Cached screen coordinates for cutout regions.
    private var cutoutScreenCorners: [[CGPoint]] = []

    /// The background color for non-downloaded areas (semi-transparent gray).
    /// Uses alpha to allow the underlying map to show through, providing better
    /// visual feedback about download status while still indicating non-downloaded areas.
    private let overlayColor = UIColor.systemGray.withAlphaComponent(0.6)

    /// The color for grid lines.
    private let gridLineColor = UIColor.white.withAlphaComponent(0.6)

    /// The width of grid lines.
    private let gridLineWidth: CGFloat = 1.5

    /// Minimum cell size in pixels to show download icon.
    private let minCellSizeForIcon: CGFloat = 60

    /// Cached download icon image.
    private lazy var downloadIcon: UIImage? = {
        let config = UIImage.SymbolConfiguration(pointSize: 28, weight: .medium)
        return UIImage(systemName: "square.and.arrow.down", withConfiguration: config)?
            .withTintColor(.white, renderingMode: .alwaysOriginal)
    }()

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
        isUserInteractionEnabled = true

        // Add tap gesture recognizer
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        addGestureRecognizer(tapGesture)
    }

    // MARK: - Public Methods

    /// Updates the cutout regions based on the current map view state.
    /// Call this when the map camera changes or when downloaded regions change.
    func updateCutoutRegions() {
        guard let mapView = mapView else {
            cutoutScreenCorners = []
            setNeedsDisplay()
            return
        }

        cutoutScreenCorners = cutoutBounds.compactMap { bounds in
            convertBoundsToScreenCorners(bounds, mapView: mapView)
        }
        setNeedsDisplay()
    }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        guard let mapView = mapView else { return }

        // Always recalculate screen coordinates for the current camera position
        // This ensures cutouts are correctly positioned when the map pans/zooms
        cutoutScreenCorners = cutoutBounds.compactMap { bounds in
            convertBoundsToScreenCorners(bounds, mapView: mapView)
        }

        // Create the main path that covers the entire view
        let mainPath = CGMutablePath()
        mainPath.addRect(rect)

        // Add cutout regions as holes (using evenOdd fill rule)
        for corners in cutoutScreenCorners {
            guard corners.count == 4 else { continue }
            mainPath.move(to: corners[0])
            mainPath.addLine(to: corners[1])
            mainPath.addLine(to: corners[2])
            mainPath.addLine(to: corners[3])
            mainPath.closeSubpath()
        }

        // Fill with the opaque overlay color using evenOdd rule
        // This makes the cutout regions transparent (downloaded areas show map)
        context.setFillColor(overlayColor.cgColor)
        context.addPath(mainPath)
        context.fillPath(using: .evenOdd)

        // Draw grid lines and icons for non-downloaded cells
        for cellData in gridCells {
            // Skip downloaded cells (they're transparent cutouts)
            guard !cellData.isDownloaded else { continue }

            // Skip cells outside the visible area
            guard cellData.boundingBox.intersects(rect) else { continue }

            drawGridLines(for: cellData, in: context)
            drawDownloadIcon(for: cellData)
        }
    }

    /// Draws grid lines for a cell as a quadrilateral.
    private func drawGridLines(for cellData: GridCellRenderData, in context: CGContext) {
        let corners = cellData.screenCorners
        guard corners.count == 4 else { return }

        let path = CGMutablePath()
        path.move(to: corners[0])
        path.addLine(to: corners[1])
        path.addLine(to: corners[2])
        path.addLine(to: corners[3])
        path.closeSubpath()

        context.setStrokeColor(gridLineColor.cgColor)
        context.setLineWidth(gridLineWidth)
        context.addPath(path)
        context.strokePath()
    }

    /// Draws the download icon at the center of a cell.
    private func drawDownloadIcon(for cellData: GridCellRenderData) {
        guard let icon = downloadIcon else { return }

        let bbox = cellData.boundingBox
        // Only draw icon if cell is large enough
        guard bbox.width >= minCellSizeForIcon, bbox.height >= minCellSizeForIcon else { return }

        let center = cellData.center
        let iconSize = icon.size

        let drawRect = CGRect(
            x: center.x - iconSize.width / 2,
            y: center.y - iconSize.height / 2,
            width: iconSize.width,
            height: iconSize.height
        )

        icon.draw(in: drawRect)
    }

    // MARK: - Tap Handling

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let tapPoint = gesture.location(in: self)

        // Find which cell was tapped
        for cellData in gridCells {
            // Skip downloaded cells - tapping them does nothing
            guard !cellData.isDownloaded else { continue }

            // Check if tap is inside this cell's bounding box (quick check)
            guard cellData.boundingBox.contains(tapPoint) else { continue }

            // More precise check: is the tap inside the quadrilateral?
            if isPoint(tapPoint, insideQuadrilateral: cellData.screenCorners) {
                onCellTapped?(cellData.cell)
                return
            }
        }
    }

    /// Checks if a point is inside a quadrilateral using ray casting.
    private func isPoint(_ point: CGPoint, insideQuadrilateral corners: [CGPoint]) -> Bool {
        guard corners.count == 4 else { return false }

        let path = UIBezierPath()
        path.move(to: corners[0])
        path.addLine(to: corners[1])
        path.addLine(to: corners[2])
        path.addLine(to: corners[3])
        path.close()

        return path.contains(point)
    }

    // MARK: - Coordinate Conversion

    /// Converts geographic bounds to screen corner points.
    private func convertBoundsToScreenCorners(
        _ bounds: CoordinateBounds,
        mapView: MLNMapView
    ) -> [CGPoint]? {
        // Geographic corners: NW, NE, SE, SW
        let nwCoord = CLLocationCoordinate2D(
            latitude: bounds.northeast.latitude,
            longitude: bounds.southwest.longitude
        )
        let neCoord = CLLocationCoordinate2D(
            latitude: bounds.northeast.latitude,
            longitude: bounds.northeast.longitude
        )
        let seCoord = CLLocationCoordinate2D(
            latitude: bounds.southwest.latitude,
            longitude: bounds.northeast.longitude
        )
        let swCoord = CLLocationCoordinate2D(
            latitude: bounds.southwest.latitude,
            longitude: bounds.southwest.longitude
        )

        // Convert to screen points
        let nwScreen = mapView.convert(nwCoord, toPointTo: mapView)
        let neScreen = mapView.convert(neCoord, toPointTo: mapView)
        let seScreen = mapView.convert(seCoord, toPointTo: mapView)
        let swScreen = mapView.convert(swCoord, toPointTo: mapView)

        return [nwScreen, neScreen, seScreen, swScreen]
    }
}

// MARK: - Factory Methods

extension InteractiveGridOverlayView {
    /// Creates an interactive grid overlay configured with the given map view.
    ///
    /// - Parameter mapView: The map view to attach to
    /// - Returns: A configured InteractiveGridOverlayView
    static func create(for mapView: MLNMapView) -> InteractiveGridOverlayView {
        let overlay = InteractiveGridOverlayView(frame: mapView.bounds)
        overlay.mapView = mapView
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        return overlay
    }
}
