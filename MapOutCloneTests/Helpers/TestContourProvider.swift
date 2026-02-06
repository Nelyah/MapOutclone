import Foundation
@testable import MapOutClone

/// Returns a mock contour provider for testing style JSON generation.
///
/// Uses MockContourProvider to avoid Thunderforest API dependency.
/// For tests that need to render actual contour tiles, use `makeLiveContourProvider()`.
func makeTestContourProvider() -> ContourTileProviding {
    MockContourProvider()
}

/// Returns the production contour provider for integration tests
/// that need to render actual contour tiles via MapLibre.
func makeLiveContourProvider() -> ContourTileProviding {
    ThunderforestContourProvider()
}
