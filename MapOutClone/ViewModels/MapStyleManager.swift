import Foundation

/// Manages the current map style selection and provides observable state for SwiftUI.
@Observable
final class MapStyleManager: MapStyleProviding {
    private(set) var currentStyle: MapStyle = .standard

    var availableStyles: [MapStyle] {
        MapStyle.allCases
    }

    func setStyle(_ style: MapStyle) {
        currentStyle = style
    }
}
