import Foundation
import Testing

@Suite("ActiveDownloadRegion Tests")
struct ActiveDownloadRegionTests {
    @Test("allowsTile returns true when tile is within bounds and zoom range")
    func allowsTileWithinBoundsAndZoom() {
        // Region covering roughly Switzerland at zoom 8-14
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 45.8, longitude: 5.9),
            northeast: CoordinateBounds.Coordinate(latitude: 47.8, longitude: 10.5)
        )
        let region = ActiveDownloadRegion(
            regionID: UUID(),
            bounds: bounds,
            minZoom: 8,
            maxZoom: 14
        )

        // Tile 8/133/90 covers part of Switzerland
        #expect(region.allowsTile(tileX: 133, tileY: 90, zoom: 8) == true)
    }

    @Test("allowsTile returns false when tile is outside bounds")
    func allowsTileOutsideBounds() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 45.8, longitude: 5.9),
            northeast: CoordinateBounds.Coordinate(latitude: 47.8, longitude: 10.5)
        )
        let region = ActiveDownloadRegion(
            regionID: UUID(),
            bounds: bounds,
            minZoom: 8,
            maxZoom: 14
        )

        // Tile 8/0/0 is in the Arctic, nowhere near Switzerland
        #expect(region.allowsTile(tileX: 0, tileY: 0, zoom: 8) == false)
    }

    @Test("allowsTile returns false when zoom is below minZoom")
    func allowsTileBelowMinZoom() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 45.8, longitude: 5.9),
            northeast: CoordinateBounds.Coordinate(latitude: 47.8, longitude: 10.5)
        )
        let region = ActiveDownloadRegion(
            regionID: UUID(),
            bounds: bounds,
            minZoom: 8,
            maxZoom: 14
        )

        // Zoom 6 is below minZoom 8
        #expect(region.allowsTile(tileX: 33, tileY: 22, zoom: 6) == false)
    }

    @Test("allowsTile returns false when zoom is above maxZoom")
    func allowsTileAboveMaxZoom() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 45.8, longitude: 5.9),
            northeast: CoordinateBounds.Coordinate(latitude: 47.8, longitude: 10.5)
        )
        let region = ActiveDownloadRegion(
            regionID: UUID(),
            bounds: bounds,
            minZoom: 8,
            maxZoom: 14
        )

        // Zoom 16 is above maxZoom 14
        #expect(region.allowsTile(tileX: 34000, tileY: 23000, zoom: 16) == false)
    }

    @Test("allowsTile returns true for edge-touching neighbor tile when bounds are exact")
    func allowsTileAcceptsEdgeTouchingNeighborForExactBounds() {
        let selectedTile = GridCell(tileX: 133, tileY: 90, zoom: 8)
        let region = ActiveDownloadRegion(
            regionID: UUID(),
            bounds: selectedTile.bounds,
            minZoom: 8,
            maxZoom: 14
        )

        // MapLibre intersection semantics are inclusive on boundaries.
        #expect(region.allowsTile(tileX: 134, tileY: 90, zoom: 8) == true)
    }

    @Test("allowsTile returns false for edge-touching neighbor tile when bounds are inset")
    func allowsTileRejectsEdgeTouchingNeighborForInsetBounds() {
        let selectedTile = GridCell(tileX: 133, tileY: 90, zoom: 8)
        let region = ActiveDownloadRegion(
            regionID: UUID(),
            bounds: selectedTile.bounds.inset(by: MapConfig.offlineBoundsInsetEpsilon),
            minZoom: 8,
            maxZoom: 14
        )

        // East neighbor no longer intersects after tiny inward inset.
        #expect(region.allowsTile(tileX: 134, tileY: 90, zoom: 8) == false)
    }

    @Test("allowsTile returns false for corner-touching neighbor tile when bounds are inset")
    func allowsTileRejectsCornerTouchingNeighborForInsetBounds() {
        let selectedTile = GridCell(tileX: 133, tileY: 90, zoom: 8)
        let region = ActiveDownloadRegion(
            regionID: UUID(),
            bounds: selectedTile.bounds.inset(by: MapConfig.offlineBoundsInsetEpsilon),
            minZoom: 8,
            maxZoom: 14
        )

        // Southeast neighbor no longer intersects after tiny inward inset.
        #expect(region.allowsTile(tileX: 134, tileY: 91, zoom: 8) == false)
    }
}
