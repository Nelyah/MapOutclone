import Testing

@Suite("GrayscaleOverlayService Tests")
struct GrayscaleOverlayServiceTests {
    // MARK: - shouldShowGrayscale Tests

    @Test("Shows grayscale when zoom exceeds threshold and not in download mode")
    func grayscaleAtHighZoom() {
        let result = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 12,
            isInDownloadMode: false
        )
        #expect(result == true)
    }

    @Test("Shows grayscale when in download mode regardless of zoom")
    func grayscaleInDownloadModeAtLowZoom() {
        let result = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 5,
            isInDownloadMode: true
        )
        #expect(result == true)
    }

    @Test("Shows grayscale when in download mode at high zoom")
    func grayscaleInDownloadModeAtHighZoom() {
        let result = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 15,
            isInDownloadMode: true
        )
        #expect(result == true)
    }

    @Test("No grayscale when zoom below threshold and not in download mode")
    func noGrayscaleAtLowZoom() {
        let result = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 8,
            isInDownloadMode: false
        )
        #expect(result == false)
    }

    @Test("No grayscale exactly at threshold (not exceeding)")
    func noGrayscaleAtExactThreshold() {
        let result = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 10,
            isInDownloadMode: false
        )
        #expect(result == false)
    }

    @Test("Shows grayscale just above threshold")
    func grayscaleJustAboveThreshold() {
        let result = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 10.01,
            isInDownloadMode: false
        )
        #expect(result == true)
    }

    @Test("Custom threshold is respected")
    func customThreshold() {
        // Should not show at zoom 12 with threshold 15
        let result1 = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 12,
            isInDownloadMode: false,
            grayscaleThreshold: 15
        )
        #expect(result1 == false)

        // Should show at zoom 16 with threshold 15
        let result2 = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 16,
            isInDownloadMode: false,
            grayscaleThreshold: 15
        )
        #expect(result2 == true)
    }

    // MARK: - calculateCutoutRegions Tests

    @Test("Returns empty array when no regions")
    func noCutoutsWithNoRegions() {
        let visibleBounds = makeTestBounds(swLat: 0, swLon: 0, neLat: 10, neLon: 10)
        let result = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: 12,
            downloadedRegions: []
        )
        #expect(result.isEmpty)
    }

    @Test("Only includes complete regions")
    func onlyCompleteRegionsIncluded() {
        let visibleBounds = makeTestBounds(swLat: 0, swLon: 0, neLat: 10, neLon: 10)
        let regionBounds = makeTestBounds(swLat: 1, swLon: 1, neLat: 5, neLon: 5)

        let completeRegion = makeTestRegion(bounds: regionBounds, state: .complete)
        let downloadingRegion = makeTestRegion(bounds: regionBounds, state: .downloading)
        let pendingRegion = makeTestRegion(bounds: regionBounds, state: .pending)
        let failedRegion = makeTestRegion(bounds: regionBounds, state: .failed)

        let result = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: 12,
            downloadedRegions: [completeRegion, downloadingRegion, pendingRegion, failedRegion]
        )

        #expect(result.count == 1)
    }

    @Test("Excludes regions outside visible bounds")
    func excludesRegionsOutsideBounds() {
        let visibleBounds = makeTestBounds(swLat: 0, swLon: 0, neLat: 10, neLon: 10)
        let outsideRegion = makeTestRegion(
            bounds: makeTestBounds(swLat: 20, swLon: 20, neLat: 30, neLon: 30),
            state: .complete
        )

        let result = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: 12,
            downloadedRegions: [outsideRegion]
        )

        #expect(result.isEmpty)
    }

    @Test("Includes regions that intersect visible bounds")
    func includesIntersectingRegions() {
        let visibleBounds = makeTestBounds(swLat: 0, swLon: 0, neLat: 10, neLon: 10)

        // Region that partially overlaps
        let partialRegion = makeTestRegion(
            bounds: makeTestBounds(swLat: 5, swLon: 5, neLat: 15, neLon: 15),
            state: .complete
        )

        let result = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: 12,
            downloadedRegions: [partialRegion]
        )

        #expect(result.count == 1)
    }

    @Test("Includes regions even when zoom is below region minZoom")
    func includesWhenZoomBelowMinZoom() {
        let visibleBounds = makeTestBounds(swLat: 0, swLon: 0, neLat: 10, neLon: 10)
        let region = makeTestRegion(
            bounds: makeTestBounds(swLat: 1, swLon: 1, neLat: 5, neLon: 5),
            state: .complete,
            minZoom: 10,
            maxZoom: 17
        )

        // Zoom 8 is below minZoom 10, but cutouts should still appear
        // because the download represents available offline data
        let result = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: 8,
            downloadedRegions: [region]
        )

        #expect(result.count == 1, "Cutouts should appear regardless of zoom level")
    }

    @Test("Includes regions regardless of zoom level")
    func includesRegardlessOfZoom() {
        let visibleBounds = makeTestBounds(swLat: 0, swLon: 0, neLat: 10, neLon: 10)
        let region = makeTestRegion(
            bounds: makeTestBounds(swLat: 1, swLon: 1, neLat: 5, neLon: 5),
            state: .complete,
            minZoom: 10,
            maxZoom: 14
        )

        // Zoom 16 is above maxZoom 14, but cutouts should still appear
        let aboveMax = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds, currentZoom: 16, downloadedRegions: [region]
        )
        #expect(aboveMax.count == 1, "Cutout should appear above maxZoom")

        // Zoom 12 is within range
        let inRange = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds, currentZoom: 12, downloadedRegions: [region]
        )
        #expect(inRange.count == 1, "Cutout should appear within zoom range")
    }

    @Test("Returns multiple cutouts for multiple valid regions")
    func multipleCutouts() {
        let visibleBounds = makeTestBounds(swLat: 0, swLon: 0, neLat: 20, neLon: 20)

        let region1 = makeTestRegion(
            bounds: makeTestBounds(swLat: 1, swLon: 1, neLat: 5, neLon: 5),
            state: .complete
        )
        let region2 = makeTestRegion(
            bounds: makeTestBounds(swLat: 10, swLon: 10, neLat: 15, neLon: 15),
            state: .complete
        )

        let result = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: 12,
            downloadedRegions: [region1, region2]
        )

        #expect(result.count == 2)
    }

    // MARK: - hasOfflineData Tests

    @Test("Returns true when location is within complete downloaded region")
    func hasOfflineDataWhenWithinRegion() {
        let regionBounds = makeTestBounds(swLat: 40, swLon: -75, neLat: 42, neLon: -73)
        let region = makeTestRegion(bounds: regionBounds, state: .complete)

        let coordinate = CoordinateBounds.Coordinate(latitude: 41, longitude: -74)
        let result = GrayscaleOverlayService.hasOfflineData(
            at: coordinate,
            currentZoom: 12,
            downloadedRegions: [region]
        )

        #expect(result == true)
    }

    @Test("Returns false when location is outside all regions")
    func noOfflineDataWhenOutsideRegions() {
        let regionBounds = makeTestBounds(swLat: 40, swLon: -75, neLat: 42, neLon: -73)
        let region = makeTestRegion(bounds: regionBounds, state: .complete)

        let coordinate = CoordinateBounds.Coordinate(latitude: 50, longitude: -80)
        let result = GrayscaleOverlayService.hasOfflineData(
            at: coordinate,
            currentZoom: 12,
            downloadedRegions: [region]
        )

        #expect(result == false)
    }

    @Test("Returns false when region is not complete")
    func noOfflineDataWhenRegionNotComplete() {
        let regionBounds = makeTestBounds(swLat: 40, swLon: -75, neLat: 42, neLon: -73)
        let region = makeTestRegion(bounds: regionBounds, state: .downloading)

        let coordinate = CoordinateBounds.Coordinate(latitude: 41, longitude: -74)
        let result = GrayscaleOverlayService.hasOfflineData(
            at: coordinate,
            currentZoom: 12,
            downloadedRegions: [region]
        )

        #expect(result == false)
    }

    @Test("Returns false when zoom is outside region zoom range")
    func noOfflineDataWhenZoomOutOfRange() {
        let regionBounds = makeTestBounds(swLat: 40, swLon: -75, neLat: 42, neLon: -73)
        let region = makeTestRegion(bounds: regionBounds, state: .complete, minZoom: 10, maxZoom: 14)

        let coordinate = CoordinateBounds.Coordinate(latitude: 41, longitude: -74)

        // Zoom 16 is above maxZoom 14
        let result = GrayscaleOverlayService.hasOfflineData(
            at: coordinate,
            currentZoom: 16,
            downloadedRegions: [region]
        )

        #expect(result == false)
    }

    @Test("hasOfflineData filters regions by style when provided")
    func hasOfflineDataFiltersByStyle() {
        let regionBounds = makeTestBounds(swLat: 40, swLon: -75, neLat: 42, neLon: -73)
        let terrainRegion = OfflineRegion(
            name: "Terrain Region",
            style: .terrain,
            bounds: regionBounds,
            minZoom: 10,
            maxZoom: 14,
            state: .complete
        )
        let coordinate = CoordinateBounds.Coordinate(latitude: 41, longitude: -74)

        let styleMismatch = GrayscaleOverlayService.hasOfflineData(
            at: coordinate,
            currentZoom: 12,
            downloadedRegions: [terrainRegion],
            style: .standard
        )
        let styleMatch = GrayscaleOverlayService.hasOfflineData(
            at: coordinate,
            currentZoom: 12,
            downloadedRegions: [terrainRegion],
            style: .terrain
        )

        #expect(styleMismatch == false)
        #expect(styleMatch == true)
    }

    @Test("calculateCutoutRegions filters by style when provided")
    func calculateCutoutRegionsFiltersByStyle() {
        let visibleBounds = makeTestBounds(swLat: 40, swLon: -75, neLat: 42, neLon: -73)
        let standardRegion = OfflineRegion(
            name: "Standard Region",
            style: .standard,
            bounds: visibleBounds,
            minZoom: 10,
            maxZoom: 14,
            state: .complete
        )
        let terrainRegion = OfflineRegion(
            name: "Terrain Region",
            style: .terrain,
            bounds: visibleBounds,
            minZoom: 10,
            maxZoom: 14,
            state: .complete
        )

        let standardCutouts = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: 12,
            downloadedRegions: [standardRegion, terrainRegion],
            style: .standard
        )
        let terrainCutouts = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: 12,
            downloadedRegions: [standardRegion, terrainRegion],
            style: .terrain
        )

        #expect(standardCutouts.count == 1)
        #expect(terrainCutouts.count == 1)
    }

    // MARK: - Test Helpers

    private func makeTestBounds(swLat: Double, swLon: Double, neLat: Double, neLon: Double) -> CoordinateBounds {
        CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: swLat, longitude: swLon),
            northeast: CoordinateBounds.Coordinate(latitude: neLat, longitude: neLon)
        )
    }

    private func makeTestRegion(
        bounds: CoordinateBounds,
        state: DownloadState,
        minZoom: Int = 10,
        maxZoom: Int = 17
    ) -> OfflineRegion {
        OfflineRegion(
            name: "Test Region",
            style: .standard,
            bounds: bounds,
            minZoom: minZoom,
            maxZoom: maxZoom,
            state: state
        )
    }
}
