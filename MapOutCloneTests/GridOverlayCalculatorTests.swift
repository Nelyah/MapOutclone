import CoreLocation
import Testing

@testable import MapOutClone

@Suite("GridOverlayCalculator Tests")
struct GridOverlayCalculatorTests {
    @Test("Overlay grid zoom matches canonical download zoom")
    func overlayGridZoomMatchesCanonicalDownloadZoom() {
        #expect(GridOverlayCalculator.overlayGridZoomLevel() == Int(MapConfig.grayscaleThreshold))
    }

    // MARK: - isCellDownloaded Tests

    @Suite("isCellDownloaded Tests")
    struct IsCellDownloadedTests {
        @Test("Returns false when no regions are downloaded")
        func noRegionsReturnsNotDownloaded() {
            let cell = GridCell(tileX: 133, tileY: 90, zoom: 8)

            let isDownloaded = GridOverlayCalculator.isCellDownloaded(
                cell: cell,
                currentZoom: 11,
                downloadedRegions: []
            )

            #expect(!isDownloaded)
        }

        @Test("Returns false when zoom is outside region range")
        func zoomOutsideRangeReturnsNotDownloaded() {
            let cell = GridCell(tileX: 133, tileY: 90, zoom: 8)
            let region = OfflineRegion(
                name: "Test Region",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 5.0),
                    northeast: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 12.0)
                ),
                minZoom: 10,
                maxZoom: 17
            )

            // Zoom 8 is below region's minZoom of 10
            let isDownloaded = GridOverlayCalculator.isCellDownloaded(
                cell: cell,
                currentZoom: 8,
                downloadedRegions: [region]
            )

            #expect(!isDownloaded)
        }

        @Test("Returns false when region is not complete")
        func incompleteRegionReturnsNotDownloaded() {
            let cell = GridCell(tileX: 133, tileY: 90, zoom: 8)
            var region = OfflineRegion(
                name: "Test Region",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 5.0),
                    northeast: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 12.0)
                ),
                minZoom: 10,
                maxZoom: 17
            )
            region.state = .downloading

            let isDownloaded = GridOverlayCalculator.isCellDownloaded(
                cell: cell,
                currentZoom: 11,
                downloadedRegions: [region]
            )

            #expect(!isDownloaded)
        }

        @Test("Returns true when cell center is inside downloaded region")
        func cellCenterInsideDownloadedRegion() {
            // Cell for Switzerland area (zoom 8, tile 133,90)
            let cell = GridCell(tileX: 133, tileY: 90, zoom: 8)
            let cellCenter = cell.bounds.center

            // Create a region that contains the cell center
            var region = OfflineRegion(
                name: "Test Region",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(
                        latitude: cellCenter.latitude - 5,
                        longitude: cellCenter.longitude - 5
                    ),
                    northeast: CoordinateBounds.Coordinate(
                        latitude: cellCenter.latitude + 5,
                        longitude: cellCenter.longitude + 5
                    )
                ),
                minZoom: 10,
                maxZoom: 17
            )
            region.state = .complete

            let isDownloaded = GridOverlayCalculator.isCellDownloaded(
                cell: cell,
                currentZoom: 11,
                downloadedRegions: [region]
            )

            #expect(isDownloaded)
        }

        @Test("Returns false when cell center is outside downloaded region")
        func cellCenterOutsideDownloadedRegion() {
            let cell = GridCell(tileX: 133, tileY: 90, zoom: 8)

            // Create a region that doesn't contain the cell center (far away)
            var region = OfflineRegion(
                name: "Test Region",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: -10.0, longitude: -10.0),
                    northeast: CoordinateBounds.Coordinate(latitude: -5.0, longitude: -5.0)
                ),
                minZoom: 10,
                maxZoom: 17
            )
            region.state = .complete

            let isDownloaded = GridOverlayCalculator.isCellDownloaded(
                cell: cell,
                currentZoom: 11,
                downloadedRegions: [region]
            )

            #expect(!isDownloaded)
        }

        @Test("Returns false when style does not match downloaded region style")
        func styleMismatchReturnsNotDownloaded() {
            let cell = GridCell(tileX: 133, tileY: 90, zoom: 8)
            let cellCenter = cell.bounds.center

            var region = OfflineRegion(
                name: "Terrain Region",
                style: .terrain,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(
                        latitude: cellCenter.latitude - 5,
                        longitude: cellCenter.longitude - 5
                    ),
                    northeast: CoordinateBounds.Coordinate(
                        latitude: cellCenter.latitude + 5,
                        longitude: cellCenter.longitude + 5
                    )
                ),
                minZoom: 10,
                maxZoom: 17
            )
            region.state = .complete

            let isDownloaded = GridOverlayCalculator.isCellDownloaded(
                cell: cell,
                currentZoom: 11,
                downloadedRegions: [region],
                style: .standard
            )

            #expect(!isDownloaded)
        }
    }

    // MARK: - calculateCutoutRegions Tests

    @Suite("calculateCutoutRegions Tests")
    struct CalculateCutoutRegionsTests {
        @Test("Returns empty array when no regions are downloaded")
        func noRegionsReturnsEmpty() {
            let visibleBounds = CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 5.0),
                northeast: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 12.0)
            )

            let cutouts = GridOverlayCalculator.calculateCutoutRegions(
                visibleBounds: visibleBounds,
                currentZoom: 11,
                downloadedRegions: []
            )

            #expect(cutouts.isEmpty)
        }

        @Test("Returns empty array when region is not complete")
        func incompleteRegionReturnsEmpty() {
            let visibleBounds = CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 5.0),
                northeast: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 12.0)
            )

            var region = OfflineRegion(
                name: "Test Region",
                style: .standard,
                bounds: visibleBounds,
                minZoom: 10,
                maxZoom: 17
            )
            region.state = .downloading

            let cutouts = GridOverlayCalculator.calculateCutoutRegions(
                visibleBounds: visibleBounds,
                currentZoom: 11,
                downloadedRegions: [region]
            )

            #expect(cutouts.isEmpty)
        }

        @Test("Returns empty array when region doesn't intersect visible bounds")
        func nonIntersectingRegionReturnsEmpty() {
            let visibleBounds = CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 5.0),
                northeast: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 12.0)
            )

            // Region in South America, doesn't intersect with Europe
            var region = OfflineRegion(
                name: "Test Region",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: -40.0, longitude: -70.0),
                    northeast: CoordinateBounds.Coordinate(latitude: -30.0, longitude: -60.0)
                ),
                minZoom: 10,
                maxZoom: 17
            )
            region.state = .complete

            let cutouts = GridOverlayCalculator.calculateCutoutRegions(
                visibleBounds: visibleBounds,
                currentZoom: 11,
                downloadedRegions: [region]
            )

            #expect(cutouts.isEmpty)
        }

        @Test("Returns bounds when region is complete and intersects visible area")
        func completedIntersectingRegionReturnsBounds() {
            let visibleBounds = CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 5.0),
                northeast: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 12.0)
            )

            let regionBounds = CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
                northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 10.0)
            )

            var region = OfflineRegion(
                name: "Test Region",
                style: .standard,
                bounds: regionBounds,
                minZoom: 10,
                maxZoom: 17
            )
            region.state = .complete

            let cutouts = GridOverlayCalculator.calculateCutoutRegions(
                visibleBounds: visibleBounds,
                currentZoom: 11,
                downloadedRegions: [region]
            )

            #expect(cutouts.count == 1)
            #expect(cutouts.first == regionBounds)
        }

        @Test("Returns only cutouts matching requested style")
        func returnsOnlyStyleMatchedCutouts() {
            let visibleBounds = CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 5.0),
                northeast: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 12.0)
            )

            var standardRegion = OfflineRegion(
                name: "Standard Region",
                style: .standard,
                bounds: visibleBounds,
                minZoom: 10,
                maxZoom: 17
            )
            standardRegion.state = .complete

            var terrainRegion = OfflineRegion(
                name: "Terrain Region",
                style: .terrain,
                bounds: visibleBounds,
                minZoom: 10,
                maxZoom: 17
            )
            terrainRegion.state = .complete

            let standardCutouts = GridOverlayCalculator.calculateCutoutRegions(
                visibleBounds: visibleBounds,
                currentZoom: 11,
                downloadedRegions: [standardRegion, terrainRegion],
                style: .standard
            )
            let terrainCutouts = GridOverlayCalculator.calculateCutoutRegions(
                visibleBounds: visibleBounds,
                currentZoom: 11,
                downloadedRegions: [standardRegion, terrainRegion],
                style: .terrain
            )

            #expect(standardCutouts.count == 1)
            #expect(terrainCutouts.count == 1)
        }

        @Test("Returns cutout regardless of zoom level")
        func zoomIndependentCutouts() {
            let visibleBounds = CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 5.0),
                northeast: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 12.0)
            )

            var region = OfflineRegion(
                name: "Test Region",
                style: .standard,
                bounds: visibleBounds,
                minZoom: 10,
                maxZoom: 17
            )
            region.state = .complete

            // Zoom 8 is below region's minZoom of 10, but cutouts should still appear
            // because the download represents available offline data
            let cutouts = GridOverlayCalculator.calculateCutoutRegions(
                visibleBounds: visibleBounds,
                currentZoom: 8,
                downloadedRegions: [region]
            )

            #expect(cutouts.count == 1, "Cutouts should appear regardless of zoom level")
        }

        @Test("Returns multiple bounds for multiple valid regions")
        func multipleRegionsReturnMultipleBounds() {
            let visibleBounds = CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 5.0),
                northeast: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 12.0)
            )

            var region1 = OfflineRegion(
                name: "Region 1",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 6.0),
                    northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
                ),
                minZoom: 10,
                maxZoom: 17
            )
            region1.state = .complete

            var region2 = OfflineRegion(
                name: "Region 2",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0),
                    northeast: CoordinateBounds.Coordinate(latitude: 49.0, longitude: 11.0)
                ),
                minZoom: 10,
                maxZoom: 17
            )
            region2.state = .complete

            let cutouts = GridOverlayCalculator.calculateCutoutRegions(
                visibleBounds: visibleBounds,
                currentZoom: 11,
                downloadedRegions: [region1, region2]
            )

            #expect(cutouts.count == 2)
        }
    }
}
