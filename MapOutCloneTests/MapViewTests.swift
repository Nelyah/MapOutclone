import SwiftUI
import Testing

@testable import MapOutClone

@Suite("MapView Tests")
struct MapViewTests {
    @Test("MapView can be instantiated with style manager")
    func mapViewCanBeInstantiatedWithStyleManager() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        #expect(mapView != nil)
    }

    @Test("MapView conforms to UIViewRepresentable")
    func mapViewConformsToUIViewRepresentable() {
        let styleManager = MapStyleManager()
        let _: any UIViewRepresentable = MapView(styleManager: styleManager)
    }
}
