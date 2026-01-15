import Foundation

/// Mock implementation of MapStyleProviding for unit tests.
/// This mock allows testing code that depends on MapStyleProviding without requiring the real manager.
final class MockMapStyleProvider: MapStyleProviding {
    private(set) var currentStyle: MapStyle = .standard
    var availableStyles: [MapStyle] = MapStyle.allCases
    var setStyleCallCount = 0
    var lastSetStyle: MapStyle?

    /// Sets the current style and tracks the call for verification.
    func setStyle(_ style: MapStyle) {
        currentStyle = style
        lastSetStyle = style
        setStyleCallCount += 1
    }
}
