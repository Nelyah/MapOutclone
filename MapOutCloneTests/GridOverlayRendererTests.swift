import CoreGraphics
import Testing

@testable import MapOutClone

@Suite("GridOverlayRenderer Tests")
struct GridOverlayRendererTests {
    // MARK: - CellRenderData Tests

    @Test("Bounding box is calculated correctly for axis-aligned rectangle")
    func boundingBoxForAxisAlignedRectangle() {
        let cell = GridCell(tileX: 0, tileY: 0, zoom: 8)
        let corners = [
            CGPoint(x: 100, y: 100), // NW
            CGPoint(x: 200, y: 100), // NE
            CGPoint(x: 200, y: 200), // SE
            CGPoint(x: 100, y: 200), // SW
        ]

        let renderData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: corners,
            isSelected: false,
            estimatedSize: 1000,
            depth: 0
        )

        let bbox = renderData.boundingBox
        #expect(bbox.origin.x == 100)
        #expect(bbox.origin.y == 100)
        #expect(bbox.width == 100)
        #expect(bbox.height == 100)
    }

    @Test("Bounding box is calculated correctly for rotated quadrilateral")
    func boundingBoxForRotatedQuadrilateral() {
        // Simulate a 45-degree rotated square
        let cell = GridCell(tileX: 0, tileY: 0, zoom: 8)
        let corners = [
            CGPoint(x: 150, y: 100), // NW (top)
            CGPoint(x: 200, y: 150), // NE (right)
            CGPoint(x: 150, y: 200), // SE (bottom)
            CGPoint(x: 100, y: 150), // SW (left)
        ]

        let renderData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: corners,
            isSelected: false,
            estimatedSize: 1000,
            depth: 0
        )

        let bbox = renderData.boundingBox
        #expect(bbox.origin.x == 100)
        #expect(bbox.origin.y == 100)
        #expect(bbox.width == 100)
        #expect(bbox.height == 100)
    }

    @Test("Center is calculated correctly for axis-aligned rectangle")
    func centerForAxisAlignedRectangle() {
        let cell = GridCell(tileX: 0, tileY: 0, zoom: 8)
        let corners = [
            CGPoint(x: 100, y: 100),
            CGPoint(x: 200, y: 100),
            CGPoint(x: 200, y: 200),
            CGPoint(x: 100, y: 200),
        ]

        let renderData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: corners,
            isSelected: false,
            estimatedSize: 1000,
            depth: 0
        )

        let center = renderData.center
        #expect(center.x == 150)
        #expect(center.y == 150)
    }

    @Test("Center is calculated correctly for rotated quadrilateral")
    func centerForRotatedQuadrilateral() {
        let cell = GridCell(tileX: 0, tileY: 0, zoom: 8)
        // Rotated diamond shape centered at (150, 150)
        let corners = [
            CGPoint(x: 150, y: 100), // top
            CGPoint(x: 200, y: 150), // right
            CGPoint(x: 150, y: 200), // bottom
            CGPoint(x: 100, y: 150), // left
        ]

        let renderData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: corners,
            isSelected: false,
            estimatedSize: 1000,
            depth: 0
        )

        let center = renderData.center
        #expect(center.x == 150)
        #expect(center.y == 150)
    }

    @Test("Bounding box handles irregular quadrilateral")
    func boundingBoxForIrregularQuadrilateral() {
        // Simulate a trapezoid (what tiles look like when map is rotated)
        let cell = GridCell(tileX: 0, tileY: 0, zoom: 8)
        let corners = [
            CGPoint(x: 120, y: 80), // NW
            CGPoint(x: 220, y: 100), // NE
            CGPoint(x: 200, y: 180), // SE
            CGPoint(x: 100, y: 160), // SW
        ]

        let renderData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: corners,
            isSelected: false,
            estimatedSize: 1000,
            depth: 0
        )

        let bbox = renderData.boundingBox
        // Bounding box should contain all corners
        #expect(bbox.origin.x == 100)
        #expect(bbox.origin.y == 80)
        #expect(bbox.maxX == 220)
        #expect(bbox.maxY == 180)
    }

    @Test("Empty corners return zero bounding box")
    func emptyCornersBoundingBox() {
        let cell = GridCell(tileX: 0, tileY: 0, zoom: 8)
        let renderData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: [],
            isSelected: false,
            estimatedSize: 1000,
            depth: 0
        )

        let bbox = renderData.boundingBox
        #expect(bbox == .zero)
    }

    @Test("Empty corners return zero center")
    func emptyCornersCenter() {
        let cell = GridCell(tileX: 0, tileY: 0, zoom: 8)
        let renderData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: [],
            isSelected: false,
            estimatedSize: 1000,
            depth: 0
        )

        let center = renderData.center
        #expect(center == .zero)
    }

    // MARK: - Selection State Tests

    @Test("Selected state is preserved in render data")
    func selectedStatePreserved() {
        let cell = GridCell(tileX: 5, tileY: 3, zoom: 8)
        let corners = [CGPoint](repeating: .zero, count: 4)

        let selectedData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: corners,
            isSelected: true,
            estimatedSize: 5000,
            depth: 0
        )

        let unselectedData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: corners,
            isSelected: false,
            estimatedSize: 5000,
            depth: 0
        )

        #expect(selectedData.isSelected == true)
        #expect(unselectedData.isSelected == false)
    }

    @Test("Estimated size is preserved in render data")
    func estimatedSizePreserved() {
        let cell = GridCell(tileX: 5, tileY: 3, zoom: 8)
        let corners = [CGPoint](repeating: .zero, count: 4)

        let renderData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: corners,
            isSelected: false,
            estimatedSize: 8_500_000_000,
            depth: 0
        )

        #expect(renderData.estimatedSize == 8_500_000_000)
    }
}

// MARK: - Rotation Documentation Tests

@Suite("Grid Rotation Bug Documentation")
struct GridRotationBugTests {
    /// Documents the rotation bug that was fixed.
    /// Previously, cells were rendered as axis-aligned rectangles using only 2 corners.
    /// Now they are rendered as quadrilaterals using all 4 corners.
    @Test("Quadrilateral corners order is NW, NE, SE, SW")
    func cornersOrderIsCorrect() {
        // When the map is not rotated:
        // - NW should be top-left
        // - NE should be top-right
        // - SE should be bottom-right
        // - SW should be bottom-left
        let corners = [
            CGPoint(x: 0, y: 0), // NW - top-left
            CGPoint(x: 100, y: 0), // NE - top-right
            CGPoint(x: 100, y: 100), // SE - bottom-right
            CGPoint(x: 0, y: 100), // SW - bottom-left
        ]

        // Verify the path would be drawn clockwise
        let northWest = corners[0]
        let northEast = corners[1]
        let southEast = corners[2]
        let southWest = corners[3]

        // NW to NE moves right (x increases)
        #expect(northEast.x > northWest.x)
        #expect(northEast.y == northWest.y)

        // NE to SE moves down (y increases)
        #expect(southEast.x == northEast.x)
        #expect(southEast.y > northEast.y)

        // SE to SW moves left (x decreases)
        #expect(southWest.x < southEast.x)
        #expect(southWest.y == southEast.y)
    }

    /// When the map is rotated, the corners still represent geographic positions
    /// but their screen positions form a rotated quadrilateral.
    @Test("Rotated map produces rotated quadrilateral")
    func rotatedMapProducesRotatedQuadrilateral() {
        // Simulate 45-degree rotation: geographic north points to screen top-right
        // This means NW corner appears at top, NE at right, SE at bottom, SW at left
        let corners = [
            CGPoint(x: 150, y: 50), // NW - now at top
            CGPoint(x: 250, y: 150), // NE - now at right
            CGPoint(x: 150, y: 250), // SE - now at bottom
            CGPoint(x: 50, y: 150), // SW - now at left
        ]

        let cell = GridCell(tileX: 0, tileY: 0, zoom: 8)
        let renderData = GridOverlayRenderer.CellRenderData(
            cell: cell,
            screenCorners: corners,
            isSelected: false,
            estimatedSize: 1000,
            depth: 0
        )

        // The quadrilateral should be drawable and have correct center
        let center = renderData.center
        #expect(center.x == 150)
        #expect(center.y == 150)

        // Bounding box should encompass all corners
        let bbox = renderData.boundingBox
        #expect(bbox.minX == 50)
        #expect(bbox.minY == 50)
        #expect(bbox.maxX == 250)
        #expect(bbox.maxY == 250)
    }
}
