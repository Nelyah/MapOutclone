import CoreGraphics
import CoreLocation
import Testing

@Suite("MapScreenGeometry Tests")
struct MapScreenGeometryTests {
    @Test("coordinateCorners returns NW NE SE SW order")
    func coordinateCornersOrder() {
        let bounds = CoordinateBounds(
            southwest: CLLocationCoordinate2D(latitude: 10.0, longitude: 20.0),
            northeast: CLLocationCoordinate2D(latitude: 12.0, longitude: 22.0)
        )

        let corners = MapScreenGeometry.coordinateCorners(for: bounds)

        #expect(corners.count == 4)
        #expect(corners[0].latitude == 12.0)
        #expect(corners[0].longitude == 20.0)
        #expect(corners[1].latitude == 12.0)
        #expect(corners[1].longitude == 22.0)
        #expect(corners[2].latitude == 10.0)
        #expect(corners[2].longitude == 22.0)
        #expect(corners[3].latitude == 10.0)
        #expect(corners[3].longitude == 20.0)
    }

    @Test("screenCorners uses converter closure for each corner")
    func screenCornersUsesConverter() {
        let bounds = CoordinateBounds(
            southwest: CLLocationCoordinate2D(latitude: 10.0, longitude: 20.0),
            northeast: CLLocationCoordinate2D(latitude: 12.0, longitude: 22.0)
        )

        let corners = MapScreenGeometry.screenCorners(for: bounds) { coordinate in
            CGPoint(x: coordinate.longitude, y: coordinate.latitude)
        }

        #expect(corners == [
            CGPoint(x: 20.0, y: 12.0),
            CGPoint(x: 22.0, y: 12.0),
            CGPoint(x: 22.0, y: 10.0),
            CGPoint(x: 20.0, y: 10.0),
        ])
    }

    @Test("quadrilateral computes bounding box and center")
    func quadrilateralBoundingBoxAndCenter() {
        let quad = MapScreenGeometry.Quadrilateral(corners: [
            CGPoint(x: 1.0, y: 1.0),
            CGPoint(x: 5.0, y: 1.0),
            CGPoint(x: 5.0, y: 3.0),
            CGPoint(x: 1.0, y: 3.0),
        ])

        #expect(quad.boundingBox == CGRect(x: 1.0, y: 1.0, width: 4.0, height: 2.0))
        #expect(quad.center == CGPoint(x: 3.0, y: 2.0))
    }

    @Test("quadrilateral contains performs point-in-polygon hit test")
    func quadrilateralContainsPoint() {
        let quad = MapScreenGeometry.Quadrilateral(corners: [
            CGPoint(x: 0.0, y: 0.0),
            CGPoint(x: 10.0, y: 0.0),
            CGPoint(x: 10.0, y: 10.0),
            CGPoint(x: 0.0, y: 10.0),
        ])

        #expect(quad.contains(CGPoint(x: 5.0, y: 5.0)))
        #expect(!quad.contains(CGPoint(x: 15.0, y: 5.0)))
    }
}
