import MapLibre
import UIKit

/// A UIView overlay that draws a semi-transparent gray layer over the map
/// with transparent "cutouts" for downloaded regions.
///
/// This creates a visual distinction between:
/// - Downloaded areas: Full color (transparent overlay = map shows through)
/// - Non-downloaded areas: Desaturated appearance (gray overlay dims the map)
///
/// The overlay uses `evenOdd` fill rule to create transparent holes
/// for each downloaded region.
final class DesaturationOverlayView: UIView {
    // MARK: - Types

    /// Data needed to render a cutout region.
    struct CutoutRegion {
        let bounds: CoordinateBounds
        /// Four corner points in screen coordinates: [NW, NE, SE, SW]
        let screenCorners: [CGPoint]
    }

    // MARK: - Properties

    /// The map view used for coordinate conversion.
    weak var mapView: MLNMapView?

    /// Regions that should be "cut out" (shown in full color).
    var cutoutBounds: [CoordinateBounds] = [] {
        didSet {
            updateCutoutRegions()
        }
    }

    /// Cached screen coordinates for cutout regions.
    private var cutoutRegions: [CutoutRegion] = []

    /// The color used for the desaturation overlay.
    private let overlayColor = UIColor.gray.withAlphaComponent(0.4)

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

    // MARK: - Public Methods

    /// Updates the cutout regions based on the current map view state.
    /// Call this when the map camera changes or when downloaded regions change.
    func updateCutoutRegions() {
        guard let mapView else {
            cutoutRegions = []
            setNeedsDisplay()
            return
        }

        cutoutRegions = cutoutBounds.compactMap { bounds in
            convertBoundsToScreenCorners(bounds, mapView: mapView)
        }
        setNeedsDisplay()
    }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }

        // Create the main path that covers the entire view
        let mainPath = CGMutablePath()
        mainPath.addRect(rect)

        // Add cutout regions as holes (using evenOdd fill rule)
        for cutout in cutoutRegions {
            guard cutout.screenCorners.count == 4 else { continue }

            // Add the cutout quadrilateral
            mainPath.move(to: cutout.screenCorners[0])
            mainPath.addLine(to: cutout.screenCorners[1])
            mainPath.addLine(to: cutout.screenCorners[2])
            mainPath.addLine(to: cutout.screenCorners[3])
            mainPath.closeSubpath()
        }

        // Fill with the overlay color using evenOdd rule
        // This makes the cutout regions transparent
        context.setFillColor(overlayColor.cgColor)
        context.addPath(mainPath)
        context.fillPath(using: .evenOdd)
    }

    // MARK: - Private Methods

    /// Converts geographic bounds to screen corner points.
    private func convertBoundsToScreenCorners(
        _ bounds: CoordinateBounds,
        mapView: MLNMapView
    ) -> CutoutRegion? {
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

        let screenCorners = [nwScreen, neScreen, seScreen, swScreen]

        return CutoutRegion(bounds: bounds, screenCorners: screenCorners)
    }
}

// MARK: - Factory Methods

extension DesaturationOverlayView {
    /// Creates a desaturation overlay configured with the given map view.
    ///
    /// - Parameter mapView: The map view to attach to
    /// - Returns: A configured DesaturationOverlayView
    static func create(for mapView: MLNMapView) -> DesaturationOverlayView {
        let overlay = DesaturationOverlayView(frame: mapView.bounds)
        overlay.mapView = mapView
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        return overlay
    }
}
