import Foundation
import Testing

/// Placeholder test suite for the hostless unit test target.
/// Real tests will be moved here from MapOutCloneTests.
@Suite("Placeholder Tests")
struct PlaceholderTests {
    @Test("Unit test target is correctly configured")
    func unitTestTargetWorks() {
        // This test verifies that the hostless test target is correctly set up
        // and can import and test the main app module without MapLibre.
        let bounds = CoordinateBounds(
            southwest: .init(latitude: 48.0, longitude: 2.0),
            northeast: .init(latitude: 49.0, longitude: 3.0)
        )
        // Use southwest/northeast properties instead of center to avoid CoreLocation dependency
        #expect(bounds.southwest.latitude == 48.0)
        #expect(bounds.northeast.latitude == 49.0)
    }
}
