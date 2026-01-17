import CoreLocation
import Testing

@Suite("TileSizeEstimator Tests")
struct TileSizeEstimatorTests {
    // MARK: - Tile Count Tests

    @Test("Calculates single tile for small region at low zoom")
    func singleTileAtLowZoom() {
        // A small region that fits within one tile at zoom 8
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.75, longitude: 7.95),
            northeast: CoordinateBounds.Coordinate(latitude: 46.85, longitude: 8.05)
        )

        let count = TileSizeEstimator.tileCount(bounds: bounds, zoom: 8)

        #expect(count == 1)
    }

    @Test("Calculates multiple tiles for larger region")
    func multipleTilesForLargerRegion() {
        // A region spanning multiple tiles at zoom 10
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.5, longitude: 9.0)
        )

        let count = TileSizeEstimator.tileCount(bounds: bounds, zoom: 10)

        // Should span multiple tiles
        #expect(count >= 4)
    }

    @Test("Calculates tiles for small region")
    func tilesForSmallRegion() {
        // Small region in Switzerland
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // At zoom 8, this should be a few tiles
        let count = TileSizeEstimator.tileCount(bounds: bounds, zoom: 8)

        #expect(count > 0)
        #expect(count < 20) // Sanity check - small region shouldn't need many tiles
    }

    @Test("Tile count increases with zoom level")
    func tileCountIncreasesWithZoom() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let countZoom8 = TileSizeEstimator.tileCount(bounds: bounds, zoom: 8)
        let countZoom10 = TileSizeEstimator.tileCount(bounds: bounds, zoom: 10)
        let countZoom12 = TileSizeEstimator.tileCount(bounds: bounds, zoom: 12)

        #expect(countZoom10 > countZoom8)
        #expect(countZoom12 > countZoom10)
    }

    @Test("Tile count returns zero for invalid bounds")
    func tileCountReturnsZeroForInvalidBounds() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0)
        )

        let count = TileSizeEstimator.tileCount(bounds: bounds, zoom: 8)

        #expect(count == 0)
    }

    // MARK: - Size Estimation Tests

    @Test("Estimates non-zero size for valid region")
    func estimatesNonZeroSize() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let size = TileSizeEstimator.estimateSize(bounds: bounds, minZoom: 8, maxZoom: 12)

        #expect(size > 0)
    }

    @Test("Size includes hillshade tiles")
    func sizeIncludesHillshadeTiles() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Calculate expected size manually
        var expectedTiles: Int64 = 0
        for zoom in 8 ... 12 {
            expectedTiles += Int64(TileSizeEstimator.tileCount(bounds: bounds, zoom: zoom))
        }
        // Hillshade tiles (max zoom 14, but we only go to 12)
        for zoom in 8 ... 12 {
            expectedTiles += Int64(TileSizeEstimator.tileCount(bounds: bounds, zoom: zoom))
        }

        let expectedSize = expectedTiles * TileSizeEstimator.averageTileSizeBytes
        let actualSize = TileSizeEstimator.estimateSize(bounds: bounds, minZoom: 8, maxZoom: 12)

        #expect(actualSize == expectedSize)
    }

    @Test("Size increases with higher max zoom")
    func sizeIncreasesWithHigherMaxZoom() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let sizeZoom12 = TileSizeEstimator.estimateSize(bounds: bounds, minZoom: 8, maxZoom: 12)
        let sizeZoom14 = TileSizeEstimator.estimateSize(bounds: bounds, minZoom: 8, maxZoom: 14)
        let sizeZoom16 = TileSizeEstimator.estimateSize(bounds: bounds, minZoom: 8, maxZoom: 16)

        #expect(sizeZoom14 > sizeZoom12)
        #expect(sizeZoom16 > sizeZoom14)
    }

    @Test("Estimate size returns zero when min zoom exceeds max zoom")
    func estimateSizeReturnsZeroWhenMinZoomExceedsMax() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let size = TileSizeEstimator.estimateSize(bounds: bounds, minZoom: 12, maxZoom: 8)

        #expect(size == 0)
    }

    // MARK: - Coordinate Conversion Tests

    @Test("Latitude to tile Y at equator")
    func latitudeToTileYAtEquator() {
        // At the equator, latitude 0 should be in the middle
        let tileY = TileSizeEstimator.latitudeToTileY(0, zoom: 1)

        // At zoom 1, there are 2 tiles vertically (0 and 1)
        // Equator should be at Y=1 (tiles are numbered from north to south)
        #expect(tileY == 1)
    }

    @Test("Longitude to tile X at prime meridian")
    func longitudeToTileXAtPrimeMeridian() {
        // At the prime meridian, longitude 0 should be in the middle
        let tileX = TileSizeEstimator.longitudeToTileX(0, zoom: 1)

        // At zoom 1, there are 2 tiles horizontally (0 and 1)
        // Prime meridian should be at X=1 (tiles start at -180)
        #expect(tileX == 1)
    }

    @Test("Tile coordinates are consistent with tile count")
    func tileCoordinatesConsistentWithCount() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )
        let zoom = 10

        // Calculate tile range
        let minX = TileSizeEstimator.longitudeToTileX(bounds.southwest.longitude, zoom: zoom)
        let maxX = TileSizeEstimator.longitudeToTileX(bounds.northeast.longitude, zoom: zoom)
        let minY = TileSizeEstimator.latitudeToTileY(bounds.northeast.latitude, zoom: zoom)
        let maxY = TileSizeEstimator.latitudeToTileY(bounds.southwest.latitude, zoom: zoom)

        let width = abs(maxX - minX) + 1
        let height = abs(maxY - minY) + 1
        let expectedCount = width * height

        let actualCount = TileSizeEstimator.tileCount(bounds: bounds, zoom: zoom)

        #expect(actualCount == expectedCount)
    }
}
