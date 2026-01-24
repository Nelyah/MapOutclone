import Foundation

/// Returns the current production contour provider for testing.
///
/// Update this ONE function when switching providers instead of modifying all test files.
/// This prevents merge conflicts and reduces churn when provider implementations change.
func makeTestContourProvider() -> ContourTileProviding {
    ThunderforestContourProvider()
}
