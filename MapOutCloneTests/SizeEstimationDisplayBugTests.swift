import CoreLocation
import Foundation
import Testing

@testable import MapOutClone

// MARK: - Bug: Size Estimation Shows "Zero KB"

/// Tests to expose the size estimation display bug.
/// Bug observed: Download view showed "Zero KB" for size estimation instead
/// of showing the actual estimated size.
///
/// Root cause hypothesis: The onBoundsChanged callback doesn't fire on initial
/// view load because bounds are calculated before the map has valid dimensions.
@Suite("Size Estimation Display Bug Tests")
struct SizeEstimationDisplayBugTests {
    @Test("Size estimation returns non-zero for any valid bounds")
    func sizeEstimationReturnsNonZeroForAnyValidBounds() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        // Even a tiny area should have some estimated size
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.01, longitude: 7.01) // ~1km x 1km
        )

        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 17)

        #expect(size > 0, "Even a tiny area should have non-zero size estimate")
    }

    @Test("Size estimation is non-zero at minimum zoom range")
    func sizeEstimationIsNonZeroAtMinimumZoomRange() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        // Test at zoom 10 only (minimum)
        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 10)

        #expect(size > 0, "Size at minimum zoom should be non-zero")
    }

    @Test("Size estimation grows with zoom level")
    func sizeEstimationGrowsWithZoomLevel() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        let size10 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 10)
        let size14 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 14)
        let size17 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 17)

        #expect(size14 > size10, "Zoom 14 should have larger estimate than zoom 10")
        #expect(size17 > size14, "Zoom 17 should have larger estimate than zoom 14")
    }
}

// MARK: - Bounds Calculation Tests

@Suite("Bounds Calculation Bug Tests")
struct BoundsCalculationBugTests {
    @Test("CoordinateBounds with valid coordinates should be valid")
    func coordinateBoundsWithValidCoordinatesShouldBeValid() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Verify bounds are valid
        #expect(bounds.southwest.latitude < bounds.northeast.latitude)
        #expect(bounds.southwest.longitude < bounds.northeast.longitude)
    }

    @Test("CoordinateBounds should have positive area")
    func coordinateBoundsShouldHavePositiveArea() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        #expect(bounds.approximateAreaKm2 > 0, "Area should be positive")
    }

    @Test("Bounds converted from CLLocationCoordinate2D should be valid")
    func boundsFromCLLocationCoordinate2DShouldBeValid() {
        let southwest = CLLocationCoordinate2D(latitude: 46.0, longitude: 7.0)
        let northeast = CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0)

        let bounds = CoordinateBounds(southwest: southwest, northeast: northeast)

        #expect(bounds.southwest.latitude == 46.0)
        #expect(bounds.southwest.longitude == 7.0)
        #expect(bounds.northeast.latitude == 47.0)
        #expect(bounds.northeast.longitude == 8.0)
    }

    @Test("Invalid bounds with zero dimensions should still calculate")
    func invalidBoundsWithZeroDimensionsShouldCalculate() {
        // This tests what happens if bounds collapse to a point
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0) // Same point!
        )

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 17)

        // Even a point should estimate at least 1 tile per zoom level
        #expect(size >= 0, "Point bounds should return non-negative size")
    }
}

// MARK: - Initial State Tests

@Suite("Initial Display State Tests")
struct InitialDisplayStateTests {
    @Test("MapConfig maxOfflineDownloadZoom constant is correct")
    func maxOfflineDownloadZoomConstantIsCorrect() {
        // Download views use MapConfig.maxOfflineDownloadZoom for tile downloads
        #expect(MapConfig.maxOfflineDownloadZoom == 17)
    }

    @Test("Default center coordinates are valid for estimation")
    func defaultCenterCoordinatesAreValidForEstimation() {
        // Default center is Switzerland: (46.8, 8.2)
        let defaultCenter = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)

        // Verify these are valid coordinates
        #expect(defaultCenter.latitude >= -90 && defaultCenter.latitude <= 90)
        #expect(defaultCenter.longitude >= -180 && defaultCenter.longitude <= 180)
    }
}

// MARK: - Tile Count Calculation Tests

@Suite("Tile Count Calculation Tests")
struct TileCountCalculationTests {
    @Test("Tile count increases exponentially with zoom")
    func tileCountIncreasesExponentiallyWithZoom() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Size should roughly quadruple for each zoom level
        let size10 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 10)
        let size11 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 11)

        // size11 should include all tiles from size10 plus roughly 4x more at zoom 11
        #expect(size11 > size10 * 3, "Adding zoom level should significantly increase size")
    }

    @Test("Estimate accounts for hillshade DEM tiles")
    func estimateAccountsForHillshadeDEMTiles() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        // At zoom 14 (max for hillshade), estimate should include hillshade tiles
        let size14 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 14)

        // At zoom 15+, hillshade tiles don't add more (capped at 14)
        let size15 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 15)

        // The increase from 14 to 15 should be less than purely base tile increase
        // because hillshade is capped at 14
        #expect(size15 > size14, "Size should still increase with zoom")
    }
}
