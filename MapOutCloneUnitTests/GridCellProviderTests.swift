import CoreLocation
import Testing

/// Tests for GridCellProvider functionality.
@Suite("GridCellProvider Tests")
struct GridCellProviderTests {
    let provider = GridCellProvider()

    // MARK: - cellAt Tests

    @Suite("cellAt")
    struct CellAtTests {
        let provider = GridCellProvider()

        @Test("Returns cell containing coordinate")
        func cellContainsCoordinate() {
            let coordinate = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
            let cell = provider.cellAt(coordinate: coordinate, zoom: 10)

            #expect(cell.bounds.contains(coordinate))
        }

        @Test("Different zoom levels return different cells")
        func differentZoomLevels() {
            let coordinate = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
            let cellZoom8 = provider.cellAt(coordinate: coordinate, zoom: 8)
            let cellZoom10 = provider.cellAt(coordinate: coordinate, zoom: 10)

            #expect(cellZoom8.zoom == 8)
            #expect(cellZoom10.zoom == 10)
            #expect(cellZoom8.tileX != cellZoom10.tileX || cellZoom8.tileY != cellZoom10.tileY)
        }
    }

    // MARK: - cellsInBounds Tests

    @Suite("cellsInBounds")
    struct CellsInBoundsTests {
        let provider = GridCellProvider()

        @Test("Returns cells covering small bounds")
        func smallBounds() {
            // Small area in Switzerland
            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 46.5, longitude: 8.0),
                northeast: CLLocationCoordinate2D(latitude: 46.7, longitude: 8.3)
            )

            let cells = provider.cellsInBounds(bounds, zoom: 10)

            // Should return at least one cell
            #expect(!cells.isEmpty)

            // All cells should be at the correct zoom level
            #expect(cells.allSatisfy { $0.zoom == 10 })

            // Cells should cover the bounds
            let cellBounds = cells.map(\.bounds)
            let anyCoversNE = cellBounds.contains { $0.contains(bounds.northeast.clLocationCoordinate) }
            let anyCoversSW = cellBounds.contains { $0.contains(bounds.southwest.clLocationCoordinate) }
            #expect(anyCoversNE)
            #expect(anyCoversSW)
        }

        @Test("Returns single cell for point-like bounds")
        func singlePointBounds() {
            let point = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
            let bounds = CoordinateBounds(
                southwest: point,
                northeast: point
            )

            let cells = provider.cellsInBounds(bounds, zoom: 10)

            // Should return exactly one cell
            #expect(cells.count == 1)
        }

        @Test("Higher zoom levels produce more cells")
        func moreZoomMoreCells() {
            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 46.0, longitude: 7.0),
                northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 9.0)
            )

            let cellsZoom8 = provider.cellsInBounds(bounds, zoom: 8)
            let cellsZoom10 = provider.cellsInBounds(bounds, zoom: 10)

            // Higher zoom should produce more (or equal) cells
            #expect(cellsZoom10.count >= cellsZoom8.count)
        }

        @Test("Cells form a contiguous grid")
        func contiguousGrid() {
            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 46.0, longitude: 7.0),
                northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 9.0)
            )

            let cells = provider.cellsInBounds(bounds, zoom: 10)

            // Extract unique X and Y values
            let xValues = Set(cells.map(\.tileX)).sorted()
            let yValues = Set(cells.map(\.tileY)).sorted()

            // X values should be contiguous
            if xValues.count > 1 {
                for index in 0 ..< xValues.count - 1 {
                    #expect(xValues[index + 1] - xValues[index] == 1)
                }
            }

            // Y values should be contiguous
            if yValues.count > 1 {
                for index in 0 ..< yValues.count - 1 {
                    #expect(yValues[index + 1] - yValues[index] == 1)
                }
            }

            // Total cells should equal rows * columns
            #expect(cells.count == xValues.count * yValues.count)
        }

        @Test("Handles bounds crossing prime meridian")
        func boundsCrossingPrimeMeridian() {
            // Bounds crossing from negative to positive longitude
            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 50.0, longitude: -1.0),
                northeast: CLLocationCoordinate2D(latitude: 52.0, longitude: 2.0)
            )

            let cells = provider.cellsInBounds(bounds, zoom: 8)

            // Should return multiple cells
            #expect(cells.count > 1)

            // All cells should be at zoom 8
            #expect(cells.allSatisfy { $0.zoom == 8 })
        }

        @Test("Returns correct cells for equator region")
        func equatorRegion() {
            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: -1.0, longitude: 36.0),
                northeast: CLLocationCoordinate2D(latitude: 1.0, longitude: 38.0)
            )

            let cells = provider.cellsInBounds(bounds, zoom: 8)

            #expect(!cells.isEmpty)
            #expect(cells.allSatisfy { $0.zoom == 8 })
        }
    }

    @Suite("cellsInBounds edge cases")
    struct CellsInBoundsEdgeCaseTests {
        let provider = GridCellProvider()

        @Test("Handles bounds near poles without crashing")
        func boundsNearPoles() {
            // Bounds extending to extreme latitudes should be clamped, not crash
            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: -89.0, longitude: -180.0),
                northeast: CLLocationCoordinate2D(latitude: 89.0, longitude: 180.0)
            )

            let cells = provider.cellsInBounds(bounds, zoom: 8)
            #expect(!cells.isEmpty)
        }

        @Test("Handles bounds at exact Mercator limits")
        func boundsAtMercatorLimits() {
            // Latitude at exactly +-85.051129 (Mercator limit)
            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: -85.051129, longitude: -180.0),
                northeast: CLLocationCoordinate2D(latitude: 85.051129, longitude: 180.0)
            )

            let cells = provider.cellsInBounds(bounds, zoom: 8)
            #expect(!cells.isEmpty)
        }

        @Test("Does not emit out-of-range tileX at longitude 180")
        func noOutOfRangeTileXAtLongitude180() {
            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: -10.0, longitude: -180.0),
                northeast: CLLocationCoordinate2D(latitude: 10.0, longitude: 180.0)
            )

            let cells = provider.cellsInBounds(bounds, zoom: 8)
            let maxTile = (1 << 8) - 1

            #expect(cells.allSatisfy { $0.tileX >= 0 && $0.tileX <= maxTile })
        }

        @Test("Handles bounds crossing antimeridian")
        func boundsCrossingAntimeridian() {
            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: -5.0, longitude: 170.0),
                northeast: CLLocationCoordinate2D(latitude: 5.0, longitude: -170.0)
            )

            let cells = provider.cellsInBounds(bounds, zoom: 5)

            #expect(!cells.isEmpty)
            #expect(cells.contains { $0.bounds.contains(CLLocationCoordinate2D(latitude: 0.0, longitude: 175.0)) })
            #expect(cells.contains { $0.bounds.contains(CLLocationCoordinate2D(latitude: 0.0, longitude: -175.0)) })
        }
    }

    // MARK: - boundsFor Tests

    @Suite("boundsFor")
    struct BoundsForTests {
        let provider = GridCellProvider()

        @Test("Returns bounds for cell")
        func returnsBounds() {
            let cell = GridCell(tileX: 135, tileY: 90, zoom: 8)
            let bounds = provider.boundsFor(cell: cell)

            // Bounds should be valid
            #expect(bounds.northeast.latitude > bounds.southwest.latitude)
            #expect(bounds.northeast.longitude > bounds.southwest.longitude)
        }
    }

    // MARK: - displayGridZoom Tests

    @Suite("displayGridZoom")
    struct DisplayGridZoomTests {
        let provider = GridCellProvider()

        @Test("Returns valid zoom levels")
        func validZoomLevels() {
            // Test various map zoom levels
            for mapZoom in stride(from: 1.0, through: 20.0, by: 1.0) {
                let gridZoom = provider.displayGridZoom(forMapZoom: mapZoom)
                #expect(gridZoom >= GridCell.minimumDisplayZoom)
                #expect(gridZoom <= GridCell.maximumDisplayZoom)
            }
        }

        @Test("Higher map zoom produces higher or equal grid zoom")
        func higherZoomProducesHigherOrEqual() {
            let lowZoom = provider.displayGridZoom(forMapZoom: 5.0)
            let highZoom = provider.displayGridZoom(forMapZoom: 15.0)

            #expect(highZoom >= lowZoom)
        }
    }
}
