import CoreLocation
import Testing

@Suite("GeoTileMath Tests")
struct GeoTileMathTests {
    @Test("tileCoordinates clamps longitude 180 to valid max tile index")
    func tileCoordinatesClampAtEastBoundary() {
        let coordinate = CLLocationCoordinate2D(latitude: 0.0, longitude: 180.0)

        let tile = GeoTileMath.tileCoordinates(for: coordinate, zoom: 3)

        #expect(tile.x == 7)
        #expect(tile.y >= 0)
        #expect(tile.y <= 7)
    }

    @Test("tileXRanges splits antimeridian bounds into two ranges")
    func tileXRangesSplitAntimeridian() {
        let ranges = GeoTileMath.tileXRanges(
            westLongitude: 170.0,
            eastLongitude: -170.0,
            zoom: 3
        )

        #expect(ranges.count == 2)
        #expect(ranges[0] == 7 ... 7)
        #expect(ranges[1] == 0 ... 0)
    }

    @Test("mercatorTileCount for wrapped longitude equals sum of split intervals")
    func mercatorTileCountWrappedMatchesSplit() {
        let wrappedCount = GeoTileMath.mercatorTileCount(
            south: 10.0,
            north: 11.0,
            west: 170.0,
            east: -170.0,
            zoom: 6
        )

        let splitCount = GeoTileMath.mercatorTileCount(
            south: 10.0,
            north: 11.0,
            west: 170.0,
            east: 180.0,
            zoom: 6
        ) + GeoTileMath.mercatorTileCount(
            south: 10.0,
            north: 11.0,
            west: -180.0,
            east: -170.0,
            zoom: 6
        )

        #expect(wrappedCount == splitCount)
    }

    @Test("minimalLongitudeRange chooses wrapped dateline interval")
    func minimalLongitudeRangeUsesWrappedInterval() {
        let range = GeoTileMath.minimalLongitudeRange(for: [179.5, -179.5])

        #expect(range.west > range.east)
        #expect(abs(range.west - 179.5) < 0.001)
        #expect(abs(range.east + 179.5) < 0.001)
    }
}
