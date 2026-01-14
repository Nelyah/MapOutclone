import CoreLocation
import MapLibre

/// MapLibre-specific extensions for CoordinateBounds.
/// This extension is separated to allow CoordinateBounds to be used without MapLibre dependency.
extension CoordinateBounds {
    /// Initializes from MapLibre coordinate bounds.
    /// - Parameter bounds: The MapLibre coordinate bounds to convert from.
    init(_ bounds: MLNCoordinateBounds) {
        self.init(
            southwest: Coordinate(bounds.sw),
            northeast: Coordinate(bounds.ne)
        )
    }

    /// Converts to MapLibre coordinate bounds.
    var mlnCoordinateBounds: MLNCoordinateBounds {
        MLNCoordinateBounds(
            sw: southwest.clLocationCoordinate,
            ne: northeast.clLocationCoordinate
        )
    }
}
