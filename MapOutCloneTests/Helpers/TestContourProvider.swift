import Foundation
@testable import MapOutClone

/// Returns the current production contour provider for testing.
///
/// Duplicate of MapOutCloneUnitTests version (different target requires duplication).
func makeTestContourProvider() -> ContourTileProviding {
    ThunderforestContourProvider()
}
