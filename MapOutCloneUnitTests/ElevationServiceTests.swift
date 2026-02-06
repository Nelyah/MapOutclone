import CoreLocation
import Testing

@Suite("ElevationService Tests")
struct ElevationServiceTests {
    @Test("Decodes Terrarium RGB to elevation")
    func terrariumDecoding() {
        // Sea level: RGB(128, 0, 0) = 128 * 256 - 32768 = 0
        let seaLevel = ElevationService.decodeTerrarium(red: 128, green: 0, blue: 0)
        #expect(abs(seaLevel - 0.0) < 1.0)

        // Mount Everest (~8849m): roughly RGB(162, 136, 64)
        // 162 * 256 + 136 + 64/256 - 32768 = 8840.25
        let everest = ElevationService.decodeTerrarium(red: 162, green: 136, blue: 64)
        #expect(everest > 8800)
        #expect(everest < 8900)

        // Death Valley (-86m): RGB(127, 170, 0)
        // 127 * 256 + 170 - 32768 = -86
        let deathValley = ElevationService.decodeTerrarium(red: 127, green: 170, blue: 0)
        #expect(deathValley < 0)
        #expect(deathValley > -100)
    }

    @Test("Samples points along trail at interval")
    func samplePoints() {
        let geometry = [
            Coordinate(lat: 0.0, lon: 0.0),
            Coordinate(lat: 0.0, lon: 0.1), // ~11.1 km at equator
            Coordinate(lat: 0.0, lon: 0.2), // ~22.2 km total
        ]

        // Sample every 5000m should give ~5 points
        let samples = ElevationService.samplePoints(geometry, interval: 5000)

        #expect(samples.count >= 4)
        #expect(samples.count <= 6)
        #expect(samples.first?.distance == 0)
    }

    @Test("Sample points handles single point geometry")
    func singlePointGeometry() {
        let geometry = [
            Coordinate(lat: 47.0, lon: 8.0),
        ]

        let samples = ElevationService.samplePoints(geometry, interval: 100)

        #expect(samples.count == 1)
        #expect(samples.first?.distance == 0)
        #expect(samples.first?.coordinate.latitude == 47.0)
    }

    @Test("Sample points handles empty geometry")
    func emptyGeometry() {
        let geometry: [Coordinate] = []

        let samples = ElevationService.samplePoints(geometry, interval: 100)

        #expect(samples.isEmpty)
    }

    @Test("Sample points always includes last point")
    func includesLastPoint() {
        let geometry = [
            Coordinate(lat: 0.0, lon: 0.0),
            Coordinate(lat: 0.0, lon: 0.05), // ~5.55 km at equator
        ]

        // Sample every 1000m - last point at ~5550m should be included
        let samples = ElevationService.samplePoints(geometry, interval: 1000)

        // Should have first point (0m), samples at 1000m, 2000m, 3000m, 4000m, 5000m, and last point (~5550m)
        #expect(samples.count >= 6)
        // Last sample should be close to total distance
        if let lastSample = samples.last {
            #expect(lastSample.distance > 5000)
            #expect(lastSample.distance < 6000)
        }
    }

    @Test("Sample points handles duplicate consecutive geometry points")
    func duplicateConsecutivePoints() {
        // Consecutive identical points should not cause division by zero
        let geometry = [
            Coordinate(lat: 47.0, lon: 8.0),
            Coordinate(lat: 47.0, lon: 8.0), // exact duplicate
            Coordinate(lat: 47.0, lon: 8.0), // another duplicate
            Coordinate(lat: 47.1, lon: 8.1),
        ]

        let samples = ElevationService.samplePoints(geometry, interval: 1000)

        // Should not crash and should produce valid samples
        #expect(!samples.isEmpty)
        #expect(samples.first?.distance == 0)

        // All distances should be finite (no inf/nan from division by zero)
        for sample in samples {
            #expect(sample.distance.isFinite, "Distance should be finite, got \(sample.distance)")
            #expect(sample.coordinate.latitude.isFinite, "Latitude should be finite")
            #expect(sample.coordinate.longitude.isFinite, "Longitude should be finite")
        }
    }

    @Test("Tile coordinate calculation matches expected values")
    func tileCoordinates() {
        // Test known coordinates at zoom 14
        // Zurich (47.3769, 8.5417) should be at specific tile coordinates
        let zurichCoord = CLLocationCoordinate2D(latitude: 47.3769, longitude: 8.5417)
        let (tileX, tileY) = ElevationService.tileCoordinates(for: zurichCoord, zoom: 14)

        // At zoom 14, Zurich should be around tile (8583, 5745)
        #expect(tileX > 8500)
        #expect(tileX < 8700)
        #expect(tileY > 5700)
        #expect(tileY < 5800)
    }

    @Test("Pixel position within tile is valid")
    func pixelPositionWithinTile() {
        let coord = CLLocationCoordinate2D(latitude: 47.3769, longitude: 8.5417)
        let (pixelX, pixelY) = ElevationService.pixelPositionInTile(for: coord, zoom: 14, tileSize: 256)

        // Pixel position should be within tile bounds (0-255)
        #expect(pixelX >= 0)
        #expect(pixelX < 256)
        #expect(pixelY >= 0)
        #expect(pixelY < 256)
    }
}
