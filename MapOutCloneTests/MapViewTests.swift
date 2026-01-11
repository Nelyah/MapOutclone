import SwiftUI
import Testing

@testable import MapOutClone

@Suite("MapView Tests")
struct MapViewTests {
    @Test("MapView can be instantiated")
    func mapViewCanBeInstantiated() {
        let mapView = MapView()
        #expect(mapView != nil)
    }

    @Test("MapView conforms to UIViewRepresentable")
    func mapViewConformsToUIViewRepresentable() {
        // This test verifies at compile time that MapView conforms to UIViewRepresentable
        // If MapView didn't conform, this wouldn't compile
        let _: any UIViewRepresentable = MapView()
    }
}
