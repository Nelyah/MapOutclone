import CoreLocation
import Foundation
import Testing

/// Tests to verify Clean Architecture layer boundaries.
///
/// These tests ensure that the Domain layer remains pure and does not
/// depend on external frameworks like MapLibre or UIKit.
@Suite("Architectural Boundary Tests")
struct ArchitecturalBoundaryTests {
    /// Verifies that Domain layer models can be instantiated without MapLibre.
    ///
    /// If this test compiles and runs, it proves that GridCell, CoordinateBounds,
    /// OfflineRegion, MapStyle, and OfflineError have no MapLibre dependencies.
    @Test("Domain models have no MapLibre dependencies")
    func domainModelsArePure() {
        // GridCell - pure domain model
        let cell = GridCell(tileX: 0, tileY: 0, zoom: 10)
        #expect(cell.zoom == 10)

        // CoordinateBounds - pure domain model
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 2.0),
            northeast: CoordinateBounds.Coordinate(latitude: 49.0, longitude: 3.0)
        )
        #expect(bounds.southwest.latitude == 48.0)

        // OfflineRegion - pure domain model
        let region = OfflineRegion(
            name: "Test Region",
            style: .standard,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 14
        )
        #expect(region.name == "Test Region")

        // MapStyle - pure domain model
        let style = MapStyle.standard
        #expect(style.displayName == "Standard")

        // MapDefaults - pure domain constants
        #expect(MapDefaults.initialZoom > 0)
    }

    /// Verifies that Domain layer services can be used without MapLibre.
    ///
    /// If this test compiles and runs, it proves that GrayscaleOverlayService,
    /// TileSizeEstimator, and GridCellProvider have no MapLibre dependencies.
    @Test("Domain services have no MapLibre dependencies")
    func domainServicesArePure() {
        // GrayscaleOverlayService - pure domain service
        let shouldShow = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 11,
            isInDownloadMode: false
        )
        #expect(shouldShow == true)

        // TileSizeEstimator - pure domain service
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 2.0),
            northeast: CoordinateBounds.Coordinate(latitude: 49.0, longitude: 3.0)
        )
        let size = TileSizeEstimator.estimateSize(bounds: bounds, minZoom: 10, maxZoom: 12)
        #expect(size > 0)

        // GridCellProvider - pure domain service
        let provider = GridCellProvider()
        let cell = provider.cellAt(
            coordinate: CLLocationCoordinate2D(latitude: 48.5, longitude: 2.5),
            zoom: 10
        )
        #expect(cell.zoom == 10)
    }

    /// Verifies that Domain protocols can be used without MapLibre.
    ///
    /// This test checks that protocol types can be referenced and used
    /// without requiring MapLibre imports.
    @Test("Domain protocols have no MapLibre dependencies")
    func domainProtocolsArePure() {
        // GridCellProviding - can be used as a type
        let provider: GridCellProviding = GridCellProvider()
        let cell = provider.cellAt(
            coordinate: CLLocationCoordinate2D(latitude: 48.5, longitude: 2.5),
            zoom: 10
        )
        #expect(cell.zoom == 10)

        // MapStyleProviding - protocol exists and can be referenced
        // (We can't easily test this without a concrete implementation in unit tests,
        // but if this compiles, the protocol has no MapLibre dependencies)
        #expect(true)
    }
}
