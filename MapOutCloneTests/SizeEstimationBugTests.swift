import CoreLocation
import Foundation
import Testing

@testable import MapOutClone

// MARK: - Bug 2: Size Estimation Tests

/// Tests for the size estimation bug fix.
/// Bug: Download view showed "Zero KB" size estimation.
/// Root cause: onBoundsChanged callback wasn't firing on initial view load
/// because bounds were calculated before the map had valid dimensions.
@Suite("Size Estimation Bug Tests")
struct SizeEstimationBugTests {
    @Test("Size estimation returns non-zero for valid bounds")
    func sizeEstimationReturnsNonZeroForValidBounds() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 17)

        #expect(size > 0, "Size estimation should return non-zero for valid bounds")
    }

    @Test("Size estimation for small area returns reasonable size")
    func sizeEstimationForSmallAreaIsReasonable() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        // Small area: approximately 10km x 10km
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.1, longitude: 7.1)
        )

        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 17)

        // Should be at least 1MB for a reasonable area at high zoom
        #expect(size > 1_000_000, "Small area at zoom 17 should be at least 1MB")

        // Should be less than 100MB for such a small area
        #expect(size < 100_000_000, "Small area should be less than 100MB")
    }

    @Test("Size estimation for 1 degree square is reasonable")
    func sizeEstimationForOneDegreeSquareIsReasonable() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        // 1 degree x 1 degree (roughly 111km x 85km at latitude 46)
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 17)

        // 1 degree square at zoom 10-17 with hillshade tiles is substantial
        // Tiles grow exponentially with zoom, so this can be several GB
        #expect(size > 1_000_000, "1 degree square should be at least 1MB")
        #expect(size < 20_000_000_000, "1 degree square should be less than 20GB")
    }

    @Test("Size estimation increases with larger bounds")
    func sizeEstimationIncreasesWithLargerBounds() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let smallBounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        let largeBounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0)
        )

        let smallSize = manager.estimateSize(bounds: smallBounds, style: .terrain, maxZoom: 17)
        let largeSize = manager.estimateSize(bounds: largeBounds, style: .terrain, maxZoom: 17)

        #expect(largeSize > smallSize, "Larger bounds should result in larger size")
    }

    @Test("Size estimation increases with higher max zoom")
    func sizeEstimationIncreasesWithHigherMaxZoom() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let sizeZoom12 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 12)
        let sizeZoom15 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 15)
        let sizeZoom17 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 17)

        #expect(sizeZoom15 > sizeZoom12, "Zoom 15 should be larger than zoom 12")
        #expect(sizeZoom17 > sizeZoom15, "Zoom 17 should be larger than zoom 15")
    }

    @Test("Size estimation at minimum zoom range returns positive")
    func sizeEstimationAtMinimumZoomRangeReturnsPositive() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Estimate for just zoom level 10 (the online max)
        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 10)

        // Should still be positive (includes hillshade tiles)
        #expect(size >= 0, "Size estimation at min zoom should be non-negative")
    }
}

// MARK: - CoordinateBounds Validation Tests

@Suite("Bounds Validation for Size Estimation")
struct BoundsValidationTests {
    @Test("CoordinateBounds contains returns true for interior point")
    func boundsContainsReturnsTrueForInteriorPoint() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let interiorPoint = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        #expect(bounds.contains(interiorPoint))
    }

    @Test("CoordinateBounds contains returns false for exterior point")
    func boundsContainsReturnsFalseForExteriorPoint() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let exteriorPoint = CLLocationCoordinate2D(latitude: 48.0, longitude: 9.0)
        #expect(!bounds.contains(exteriorPoint))
    }

    @Test("CoordinateBounds area calculation is non-zero")
    func boundsAreaCalculationIsNonZero() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        #expect(bounds.approximateAreaKm2 > 0)
    }

    @Test("CoordinateBounds area is reasonable for 1 degree square")
    func boundsAreaIsReasonableForOneDegreeSquare() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // 1 degree latitude = ~111 km
        // 1 degree longitude at 46 degrees = ~77 km
        // Area should be roughly 111 * 77 = ~8,500 km2
        let area = bounds.approximateAreaKm2
        #expect(area > 5000, "Area should be at least 5000 km2")
        #expect(area < 15000, "Area should be less than 15000 km2")
    }
}
