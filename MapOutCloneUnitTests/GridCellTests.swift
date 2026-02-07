import CoreLocation
import Testing

/// Tests for GridCell - the tile coordinate model used for grid-based download selection.
/// Following TDD: these tests are written before the implementation.
@Suite("GridCell Tests")
struct GridCellTests {
    // MARK: - Basic Properties

    @Test("GridCell can be created with tile coordinates")
    func gridCellCanBeCreatedWithTileCoordinates() {
        let cell = GridCell(tileX: 133, tileY: 89, zoom: 8)

        #expect(cell.tileX == 133)
        #expect(cell.tileY == 89)
        #expect(cell.zoom == 8)
    }

    @Test("GridCell id is formatted correctly")
    func gridCellIdIsFormattedCorrectly() {
        let cell = GridCell(tileX: 133, tileY: 89, zoom: 8)

        #expect(cell.id == "8/133/89")
    }

    // MARK: - Bounds Calculation

    @Test("Tile 0/0/0 covers entire world longitude range")
    func tileZeroCoversEntireWorld() {
        let cell = GridCell(tileX: 0, tileY: 0, zoom: 0)
        let bounds = cell.bounds

        #expect(bounds.southwest.longitude == -180.0)
        #expect(bounds.northeast.longitude == 180.0)
    }

    @Test("Bounds calculation produces valid coordinates")
    func boundsCalculationProducesValidCoordinates() {
        let cell = GridCell(tileX: 133, tileY: 89, zoom: 8)
        let bounds = cell.bounds

        // Latitude should be between -90 and 90
        #expect(bounds.southwest.latitude >= -90)
        #expect(bounds.southwest.latitude <= 90)
        #expect(bounds.northeast.latitude >= -90)
        #expect(bounds.northeast.latitude <= 90)

        // Longitude should be between -180 and 180
        #expect(bounds.southwest.longitude >= -180)
        #expect(bounds.southwest.longitude <= 180)
        #expect(bounds.northeast.longitude >= -180)
        #expect(bounds.northeast.longitude <= 180)

        // Northeast should be north of southwest
        #expect(bounds.northeast.latitude > bounds.southwest.latitude)

        // Northeast should be east of southwest
        #expect(bounds.northeast.longitude > bounds.southwest.longitude)
    }

    @Test("Switzerland tile at zoom 8 has correct approximate location")
    func switzerlandTileHasCorrectLocation() {
        // Switzerland is roughly at 46.8N, 8.2E
        // At zoom 8, this should be around tile (133, 89)
        let cell = GridCell(tileX: 133, tileY: 89, zoom: 8)
        let bounds = cell.bounds

        // The center should be roughly in Switzerland
        let centerLat = (bounds.southwest.latitude + bounds.northeast.latitude) / 2
        let centerLon = (bounds.southwest.longitude + bounds.northeast.longitude) / 2

        // Should be in the general area of central Europe
        #expect(centerLat > 40 && centerLat < 55, "Latitude should be in Europe")
        #expect(centerLon > 0 && centerLon < 20, "Longitude should be in Europe")
    }

    @Test("Higher zoom tiles are smaller")
    func higherZoomTilesAreSmaller() {
        let zoom8Cell = GridCell(tileX: 133, tileY: 89, zoom: 8)
        let zoom10Cell = GridCell(tileX: 532, tileY: 356, zoom: 10)

        let zoom8Area = zoom8Cell.bounds.approximateAreaKm2
        let zoom10Area = zoom10Cell.bounds.approximateAreaKm2

        #expect(zoom8Area > zoom10Area, "Zoom 8 tiles should be larger than zoom 10 tiles")
    }

    // MARK: - Parent Cell Calculation

    @Test("Parent of zoom 9 cell is at zoom 8")
    func parentOfZoom9CellIsAtZoom8() {
        let child = GridCell(tileX: 266, tileY: 180, zoom: 9)
        let parent = child.parent

        #expect(parent != nil)
        #expect(parent?.zoom == 8)
    }

    @Test("Parent tile coordinates are half of child coordinates")
    func parentTileCoordinatesAreHalfOfChild() {
        // Tile (10, 6) at zoom 9 should have parent (5, 3) at zoom 8
        let child = GridCell(tileX: 10, tileY: 6, zoom: 9)
        let parent = child.parent

        #expect(parent?.tileX == 5)
        #expect(parent?.tileY == 3)
        #expect(parent?.zoom == 8)
    }

    @Test("Parent tile coordinates use integer division")
    func parentTileCoordinatesUseIntegerDivision() {
        // Tile (11, 7) at zoom 9 should have parent (5, 3) at zoom 8 (integer division)
        let child = GridCell(tileX: 11, tileY: 7, zoom: 9)
        let parent = child.parent

        #expect(parent?.tileX == 5)
        #expect(parent?.tileY == 3)
    }

    @Test("Zoom 8 cell has no parent within grid hierarchy")
    func zoom8CellHasNoParent() {
        let cell = GridCell(tileX: 133, tileY: 90, zoom: 8)

        #expect(cell.parent == nil, "Zoom 8 is the top level, should have no parent")
    }

    // MARK: - Child Cell Calculation

    @Test("Children of zoom 8 cell are at zoom 9")
    func childrenOfZoom8CellAreAtZoom9() {
        let parent = GridCell(tileX: 5, tileY: 3, zoom: 8)
        let children = parent.children

        #expect(children.count == 4)
        #expect(children.allSatisfy { $0.zoom == 9 })
    }

    @Test("Children tile coordinates are correct")
    func childrenTileCoordinatesAreCorrect() {
        let parent = GridCell(tileX: 5, tileY: 3, zoom: 8)
        let children = parent.children

        // Children should be at coordinates (10,6), (11,6), (10,7), (11,7)
        let expectedCoords = Set([
            "10-6",
            "11-6",
            "10-7",
            "11-7",
        ])
        let actualCoords = Set(children.map { "\($0.tileX)-\($0.tileY)" })

        #expect(actualCoords == expectedCoords)
    }

    @Test("Zoom 13 cell has no children within grid hierarchy")
    func zoom13CellHasNoChildren() {
        let cell = GridCell(tileX: 4256, tileY: 2880, zoom: 13)

        #expect(cell.children.isEmpty, "Zoom 13 is the bottom level, should have no children")
    }

    // MARK: - Descendants

    @Test("Zoom 8 cell has 4 descendants at zoom 9")
    func zoom8CellHas4DescendantsAtZoom9() {
        let cell = GridCell(tileX: 5, tileY: 3, zoom: 8)
        let descendants = cell.allDescendants

        let zoom9Descendants = descendants.filter { $0.zoom == 9 }
        #expect(zoom9Descendants.count == 4)
    }

    @Test("Zoom 8 cell has 1024 descendants at zoom 13")
    func zoom8CellHas1024DescendantsAtZoom13() {
        let cell = GridCell(tileX: 5, tileY: 3, zoom: 8)
        let descendants = cell.allDescendants

        // 4^5 = 1024 (5 zoom levels from 8 to 13)
        let zoom13Descendants = descendants.filter { $0.zoom == 13 }
        #expect(zoom13Descendants.count == 1024)
    }

    @Test("Total descendants of zoom 8 cell is 1364")
    func totalDescendantsOfZoom8CellIs1364() {
        // 4 + 16 + 64 + 256 + 1024 = 1364 (zoom 9 through 13)
        let cell = GridCell(tileX: 5, tileY: 3, zoom: 8)
        let descendants = cell.allDescendants

        #expect(descendants.count == 1364)
    }

    @Test("Zoom 12 cell has 4 descendants at zoom 13")
    func zoom12CellHas4DescendantsAtZoom13() {
        let cell = GridCell(tileX: 10, tileY: 6, zoom: 12)
        let descendants = cell.allDescendants

        #expect(descendants.count == 4)
        #expect(descendants.allSatisfy { $0.zoom == 13 })
    }

    // MARK: - Coordinate to Cell Conversion

    @Test("Coordinate in Switzerland maps to correct zoom 8 tile")
    func coordinateInSwitzerlandMapsToCorrectZoom8Tile() {
        let coordinate = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
        let cell = GridCell.from(coordinate: coordinate, zoom: 8)

        // Verify the coordinate is inside the cell's bounds (more robust test)
        #expect(cell.bounds.contains(coordinate), "Coordinate should be inside the cell")

        // The cell should be in roughly the right area (Europe)
        #expect(cell.tileX >= 130 && cell.tileX <= 140, "Tile X should be in Europe")
        #expect(cell.tileY >= 85 && cell.tileY <= 95, "Tile Y should be in Europe")
    }

    @Test("Coordinate at origin maps to correct tile")
    func coordinateAtOriginMapsToCorrectTile() {
        // (0, 0) at zoom 1 should be tile (1, 1) - just east and south of center
        let coordinate = CLLocationCoordinate2D(latitude: 0.0, longitude: 0.0)
        let cell = GridCell.from(coordinate: coordinate, zoom: 1)

        #expect(cell.tileX == 1, "X should be 1 (eastern hemisphere)")
        #expect(cell.tileY == 1, "Y should be 1 (southern hemisphere)")
    }

    @Test("Coordinate and bounds are consistent")
    func coordinateAndBoundsAreConsistent() {
        // If we create a cell from a coordinate, that coordinate should be inside the cell's bounds
        let coordinate = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
        let cell = GridCell.from(coordinate: coordinate, zoom: 10)

        #expect(cell.bounds.contains(coordinate), "Original coordinate should be inside cell bounds")
    }

    // MARK: - Display Name

    @Test("displayName shows S for southern hemisphere latitude")
    func displayNameSouthernHemisphere() {
        // Buenos Aires is roughly at -34.6S, -58.4W
        let coordinate = CLLocationCoordinate2D(latitude: -34.6, longitude: -58.4)
        let cell = GridCell.from(coordinate: coordinate, zoom: 8)

        let name = cell.displayName
        #expect(name.contains("S"), "Southern hemisphere should show 'S', got: \(name)")
        #expect(name.contains("W"), "Western hemisphere should show 'W', got: \(name)")
        #expect(!name.contains("N"), "Southern hemisphere should not show 'N', got: \(name)")
        #expect(!name.contains("E"), "Western hemisphere should not show 'E', got: \(name)")
    }

    @Test("displayName shows N and E for northern-eastern hemisphere")
    func displayNameNorthernEasternHemisphere() {
        // Zurich is roughly at 47.4N, 8.5E
        let coordinate = CLLocationCoordinate2D(latitude: 47.4, longitude: 8.5)
        let cell = GridCell.from(coordinate: coordinate, zoom: 8)

        let name = cell.displayName
        #expect(name.contains("N"), "Northern hemisphere should show 'N', got: \(name)")
        #expect(name.contains("E"), "Eastern hemisphere should show 'E', got: \(name)")
    }

    @Test("displayName uses absolute values for coordinates")
    func displayNameUsesAbsoluteValues() {
        // Southern/Western coordinates should display positive numbers with S/W suffix
        let coordinate = CLLocationCoordinate2D(latitude: -34.6, longitude: -58.4)
        let cell = GridCell.from(coordinate: coordinate, zoom: 8)

        let name = cell.displayName
        // Should not contain a minus sign since we use abs() + direction suffix
        #expect(!name.contains("-"), "Display name should not contain negative sign, got: \(name)")
    }

    // MARK: - Pole Clamping

    @Test("from(coordinate:zoom:) handles north pole without crashing")
    func fromCoordinateHandlesNorthPole() {
        let coordinate = CLLocationCoordinate2D(latitude: 90.0, longitude: 0.0)
        let cell = GridCell.from(coordinate: coordinate, zoom: 8)

        // Should not crash, should return a valid cell
        #expect(cell.zoom == 8)
        #expect(cell.tileY >= 0)
    }

    @Test("from(coordinate:zoom:) handles south pole without crashing")
    func fromCoordinateHandlesSouthPole() {
        let coordinate = CLLocationCoordinate2D(latitude: -90.0, longitude: 0.0)
        let cell = GridCell.from(coordinate: coordinate, zoom: 8)

        // Should not crash, should return a valid cell
        #expect(cell.zoom == 8)
    }

    @Test("from(coordinate:zoom:) clamps tileX at the eastern world boundary")
    func fromCoordinateClampsTileXAtEasternBoundary() {
        let coordinate = CLLocationCoordinate2D(latitude: 0.0, longitude: 180.0)
        let cell = GridCell.from(coordinate: coordinate, zoom: 8)

        #expect(cell.tileX == 255, "Tile X must stay in valid range 0...255 at zoom 8")
    }

    @Test("from(coordinate:zoom:) keeps tileX in range at longitude 180 for multiple zoom levels")
    func fromCoordinateKeepsTileXInRangeAtLongitude180() {
        for zoom in [0, 1, 8, 13] {
            let cell = GridCell.from(
                coordinate: CLLocationCoordinate2D(latitude: 0.0, longitude: 180.0),
                zoom: zoom
            )
            let maxTile = (1 << zoom) - 1
            #expect(cell.tileX >= 0 && cell.tileX <= maxTile, "tileX out of range at zoom \(zoom)")
        }
    }

    // MARK: - Hashable and Equatable

    @Test("Identical cells are equal")
    func identicalCellsAreEqual() {
        let cell1 = GridCell(tileX: 133, tileY: 89, zoom: 8)
        let cell2 = GridCell(tileX: 133, tileY: 89, zoom: 8)

        #expect(cell1 == cell2)
    }

    @Test("Different cells are not equal")
    func differentCellsAreNotEqual() {
        let cell1 = GridCell(tileX: 133, tileY: 89, zoom: 8)
        let cell2 = GridCell(tileX: 134, tileY: 89, zoom: 8)

        #expect(cell1 != cell2)
    }

    @Test("Cells can be used in a Set")
    func cellsCanBeUsedInASet() {
        let cell1 = GridCell(tileX: 133, tileY: 89, zoom: 8)
        let cell2 = GridCell(tileX: 133, tileY: 89, zoom: 8)
        let cell3 = GridCell(tileX: 134, tileY: 89, zoom: 8)

        var set = Set<GridCell>()
        set.insert(cell1)
        set.insert(cell2) // Duplicate
        set.insert(cell3)

        #expect(set.count == 2)
    }

    // MARK: - Codable

    @Test("Cell can be encoded and decoded")
    func cellCanBeEncodedAndDecoded() throws {
        let original = GridCell(tileX: 133, tileY: 89, zoom: 8)

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let data = try encoder.encode(original)
        let decoded = try decoder.decode(GridCell.self, from: data)

        #expect(decoded == original)
    }
}

// MARK: - Minimum and Maximum Zoom Constants

@Suite("GridCell Constants Tests")
struct GridCellConstantsTests {
    @Test("Minimum display zoom is 8")
    func minimumDisplayZoomIs8() {
        #expect(GridCell.minimumDisplayZoom == 8)
    }

    @Test("Maximum display zoom is 13")
    func maximumDisplayZoomIs13() {
        #expect(GridCell.maximumDisplayZoom == 13)
    }
}
