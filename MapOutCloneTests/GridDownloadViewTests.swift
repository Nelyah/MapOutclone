import CoreLocation
import Testing

@testable import MapOutClone

/// Tests for GridDownloadView - ensuring proper initialization and behavior.
@Suite("GridDownloadView Tests")
struct GridDownloadViewTests {
    // MARK: - Initial Position Tests

    @Test("Download view should preserve initial center position")
    func downloadViewPreservesInitialCenter() {
        // Given: A specific center coordinate
        let expectedCenter = CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522) // Paris

        // When: Creating the download view with that center
        let view = GridDownloadView(
            styleManager: MapStyleManager(),
            offlineManager: MockOfflineManager(),
            styleProviderFactory: TestStyleProviderFactory.make(),
            initialCenter: expectedCenter
        )

        // Then: The initial center should be preserved
        #expect(view.initialCenter != nil)
        #expect(view.initialCenter?.latitude == expectedCenter.latitude)
        #expect(view.initialCenter?.longitude == expectedCenter.longitude)
    }

    @Test("Download view should preserve initial zoom level")
    func downloadViewPreservesInitialZoom() {
        // Given: A specific zoom level
        let expectedZoom = 12.5

        // When: Creating the download view with that zoom
        let view = GridDownloadView(
            styleManager: MapStyleManager(),
            offlineManager: MockOfflineManager(),
            styleProviderFactory: TestStyleProviderFactory.make(),
            initialCenter: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
            initialZoom: expectedZoom
        )

        // Then: The initial zoom should be preserved
        #expect(view.initialZoom == expectedZoom)
    }

    @Test("Download view without initial position should use provided values not defaults")
    func downloadViewUsesProvidedValuesNotDefaults() {
        // Given: Coordinates far from the default (Switzerland 46.8, 8.2)
        let farAwayCenter = CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093) // Sydney
        let customZoom = 14.0

        // When: Creating the download view
        let view = GridDownloadView(
            styleManager: MapStyleManager(),
            offlineManager: MockOfflineManager(),
            styleProviderFactory: TestStyleProviderFactory.make(),
            initialCenter: farAwayCenter,
            initialZoom: customZoom
        )

        // Then: Should use Sydney coordinates, not Switzerland defaults
        #expect(view.initialCenter?.latitude == farAwayCenter.latitude)
        #expect(view.initialCenter?.longitude == farAwayCenter.longitude)
        #expect(view.initialZoom == customZoom)
    }
}

// MARK: - GridSelectionMapView Position Tests

@Suite("GridSelectionMapView Position Tests")
struct GridSelectionMapViewPositionTests {
    @Test("Map view should initialize at provided center and zoom")
    func mapViewInitializesAtProvidedPosition() {
        // Given: Specific position values
        let center = CLLocationCoordinate2D(latitude: 35.6762, longitude: 139.6503) // Tokyo
        let zoom = 11.0

        // When: Creating the selection map view
        let mapView = GridSelectionMapView(
            styleManager: MapStyleManager(),
            selectionManager: GridSelectionManager(offlineManager: MockOfflineManager()),
            offlineManager: MockOfflineManager(),
            styleProviderFactory: TestStyleProviderFactory.make(),
            initialCenter: center,
            initialZoom: zoom
        )

        // Then: The values should be stored for use when creating the UIView
        #expect(mapView.initialCenter?.latitude == center.latitude)
        #expect(mapView.initialCenter?.longitude == center.longitude)
        #expect(mapView.initialZoom == zoom)
    }

    @Test("Map view should not reset to default when center is provided")
    func mapViewDoesNotResetToDefault() {
        // Given: A center that is NOT the default Switzerland location
        let nonDefaultCenter = CLLocationCoordinate2D(latitude: 40.7128, longitude: -74.0060) // New York
        let nonDefaultZoom = 13.0

        // When: Creating the map view
        let mapView = GridSelectionMapView(
            styleManager: MapStyleManager(),
            selectionManager: GridSelectionManager(offlineManager: MockOfflineManager()),
            offlineManager: MockOfflineManager(),
            styleProviderFactory: TestStyleProviderFactory.make(),
            initialCenter: nonDefaultCenter,
            initialZoom: nonDefaultZoom
        )

        // Then: Should NOT be at default Switzerland coordinates (46.8, 8.2)
        #expect(mapView.initialCenter?.latitude != 46.8)
        #expect(mapView.initialCenter?.longitude != 8.2)
        #expect(mapView.initialZoom != 8) // Default zoom is 8
        #expect(mapView.initialZoom != 10) // Previous hardcoded zoom was 10
    }
}
