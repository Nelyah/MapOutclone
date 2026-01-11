import Foundation

/// Protocol for map style management, enabling dependency injection and testability.
protocol MapStyleProviding {
    var currentStyle: MapStyle { get }
    var availableStyles: [MapStyle] { get }
    func setStyle(_ style: MapStyle)
}
