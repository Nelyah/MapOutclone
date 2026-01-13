import CoreLocation
import MapLibre
import os
import SwiftUI

struct MapView: UIViewRepresentable {
    /// Maximum zoom level for online (non-downloaded) map viewing.
    /// Zoom levels beyond this require downloading the region for offline use.
    static let maxOnlineZoomLevel: Double = 10

    /// Maximum zoom level for downloaded offline regions.
    static let maxOfflineZoomLevel: Double = 17

    @Bindable var styleManager: MapStyleManager
    var offlineManager: OfflineManaging?

    /// Called when the user attempts to zoom beyond the online limit without offline data.
    var onZoomLimitReached: ((CLLocationCoordinate2D) -> Void)?

    /// Called when the zoom level changes, providing the current center and zoom.
    var onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(
            styleManager: styleManager,
            offlineManager: offlineManager,
            onZoomLimitReached: onZoomLimitReached,
            onCameraChanged: onCameraChanged
        )
    }

    func makeUIView(context: Context) -> MLNMapView {
        let mapView = MLNMapView()
        mapView.delegate = context.coordinator
        mapView.automaticallyAdjustsContentInset = false

        // Set initial camera to a reasonable location
        let initialCenter = MapDefaults.defaultCenter
        let initialZoom = MapDefaults.initialZoom
        mapView.setCenter(initialCenter, zoomLevel: initialZoom, animated: false)

        // Defer initial camera position report to avoid modifying SwiftUI state during view update.
        // This callback modifies @State properties in the parent view, which would cause
        // "Modifying state during view update" warnings if called synchronously here.
        DispatchQueue.main.async { [weak coordinator = context.coordinator] in
            coordinator?.onCameraChanged?(initialCenter, initialZoom)
        }

        // Limit zoom to prevent API rate limiting (will be lifted for downloaded regions)
        mapView.maximumZoomLevel = Self.maxOnlineZoomLevel

        configureMapView(mapView)

        return mapView
    }

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        // Update coordinator references
        context.coordinator.offlineManager = offlineManager
        context.coordinator.onZoomLimitReached = onZoomLimitReached
        context.coordinator.onCameraChanged = onCameraChanged

        // IMPORTANT: Read regions to establish SwiftUI dependency
        // This ensures updateUIView is called when regions change (e.g., download completes)
        let regionsSnapshot = offlineManager?.regions ?? []
        let completedRegionsCount = regionsSnapshot.filter { $0.state == .complete }.count
        context.coordinator.completedRegionsCount = completedRegionsCount

        // Check if style needs to change
        if context.coordinator.currentStyle != styleManager.currentStyle {
            context.coordinator.currentStyle = styleManager.currentStyle
            configureMapView(mapView)
        }

        // Update zoom limit based on offline availability
        context.coordinator.updateZoomLimit(for: mapView)
    }

    private func configureMapView(_ mapView: MLNMapView) {
        let style = styleManager.currentStyle

        if let styleURL = style.styleURL {
            // Vector style - use style JSON URL directly
            mapView.styleURL = styleURL
        } else if let tileURLTemplate = style.tileURL {
            // Raster tiles - create style JSON with raster source
            if let styleURL = RasterStyleBuilder.createStyleURL(
                tileURLTemplate: tileURLTemplate,
                styleName: "OpenTopoMap",
                filename: "raster_style.json"
            ) {
                mapView.styleURL = styleURL
            }
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, MLNMapViewDelegate {
        var currentStyle: MapStyle
        var offlineManager: OfflineManaging?
        var onZoomLimitReached: ((CLLocationCoordinate2D) -> Void)?
        var onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?
        var completedRegionsCount: Int = 0

        private let styleManager: MapStyleManager
        private var hasNotifiedZoomLimit = false

        init(
            styleManager: MapStyleManager,
            offlineManager: OfflineManaging?,
            onZoomLimitReached: ((CLLocationCoordinate2D) -> Void)?,
            onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?
        ) {
            self.styleManager = styleManager
            self.offlineManager = offlineManager
            self.onZoomLimitReached = onZoomLimitReached
            self.onCameraChanged = onCameraChanged
            currentStyle = styleManager.currentStyle
            super.init()
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            addHillshadeLayer(to: style)
            addContourLayers(to: style)
            updateZoomLimit(for: mapView)
        }

        func mapViewDidFailLoadingMap(_: MLNMapView, withError error: any Error) {
            AppLogger.map.error("Map failed to load: \(error.localizedDescription)")
        }

        func mapView(_ mapView: MLNMapView, regionDidChangeAnimated _: Bool) {
            updateZoomLimit(for: mapView)
            checkZoomLimitReached(mapView)
            // Dispatch async to avoid modifying SwiftUI state during potential view updates.
            // While delegate methods are typically called asynchronously by MapLibre,
            // some can fire synchronously during initial map configuration.
            let center = mapView.centerCoordinate
            let zoom = mapView.zoomLevel
            DispatchQueue.main.async { [weak self] in
                self?.onCameraChanged?(center, zoom)
            }
        }

        // MARK: - Zoom Limit

        func updateZoomLimit(for mapView: MLNMapView) {
            let center = mapView.centerCoordinate

            // Check if offline data is available for this region
            let hasOfflineData = offlineManager?.isRegionDownloaded(
                at: center,
                zoom: Int(MapView.maxOfflineZoomLevel),
                style: currentStyle
            ) ?? false

            let newMaxZoom = hasOfflineData ? MapView.maxOfflineZoomLevel : MapView.maxOnlineZoomLevel

            // Only update if changed to avoid layout churn
            if mapView.maximumZoomLevel != newMaxZoom {
                mapView.maximumZoomLevel = newMaxZoom

                // Reset notification flag when transitioning to higher zoom
                if newMaxZoom > MapView.maxOnlineZoomLevel {
                    hasNotifiedZoomLimit = false
                }
            }
        }

        private func checkZoomLimitReached(_ mapView: MLNMapView) {
            let center = mapView.centerCoordinate
            let currentZoom = mapView.zoomLevel

            // If at online zoom limit and no offline data, notify
            if currentZoom >= MapView.maxOnlineZoomLevel - 0.5 {
                let hasOfflineData = offlineManager?.isRegionDownloaded(
                    at: center,
                    zoom: Int(MapView.maxOfflineZoomLevel),
                    style: currentStyle
                ) ?? false

                if !hasOfflineData, !hasNotifiedZoomLimit {
                    hasNotifiedZoomLimit = true
                    // Dispatch async to avoid modifying SwiftUI state during view updates
                    DispatchQueue.main.async { [weak self] in
                        self?.onZoomLimitReached?(center)
                    }
                }
            } else {
                // Reset when zoomed out
                hasNotifiedZoomLimit = false
            }
        }

        // MARK: - Hillshade

        private func addHillshadeLayer(to style: MLNStyle) {
            // Skip if hillshade already exists (e.g., from style reload)
            guard style.source(withIdentifier: "terrain-dem") == nil else { return }

            // Create DEM source using AWS Terrain Tiles (Terrarium encoding)
            let demSource = MLNRasterDEMSource(
                identifier: "terrain-dem",
                tileURLTemplates: ["https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"],
                options: [
                    .tileSize: 256,
                    .maximumZoomLevel: 14,
                    .demEncoding: NSNumber(value: MLNDEMEncoding.terrarium.rawValue),
                ]
            )
            style.addSource(demSource)

            // Create hillshade layer
            let hillshade = MLNHillshadeStyleLayer(identifier: "hillshade", source: demSource)
            hillshade.hillshadeExaggeration = NSExpression(forConstantValue: 0.3)
            hillshade.hillshadeIlluminationDirection = NSExpression(forConstantValue: 315)
            hillshade.hillshadeShadowColor = NSExpression(forConstantValue: UIColor.black.withAlphaComponent(0.3))
            hillshade.hillshadeHighlightColor = NSExpression(forConstantValue: UIColor.white.withAlphaComponent(0.3))

            // Insert below first symbol layer so labels stay on top
            if let firstSymbol = style.layers.first(where: { $0 is MLNSymbolStyleLayer }) {
                style.insertLayer(hillshade, below: firstSymbol)
            } else {
                style.addLayer(hillshade)
            }
        }

        // MARK: - Contour Lines

        /// Adds contour lines from Thunderforest vector tiles.
        private func addContourLayers(to style: MLNStyle) {
            // Skip if already added
            guard style.source(withIdentifier: "contours") == nil else { return }

            // Create vector tile source for Thunderforest outdoors-v2
            let apiKey = Secrets.thunderforestAPIKey
            let baseURL = "https://a.tile.thunderforest.com/thunderforest.outdoors-v2"
            let tileURL = "\(baseURL)/{z}/{x}/{y}.vector.pbf?apikey=\(apiKey)"

            let contourSource = MLNVectorTileSource(
                identifier: "contours",
                tileURLTemplates: [tileURL],
                options: [
                    .minimumZoomLevel: 9,
                    .maximumZoomLevel: 14,
                ]
            )
            style.addSource(contourSource)

            // Simple contour line layer
            let contourLines = MLNLineStyleLayer(identifier: "contour-lines", source: contourSource)
            contourLines.sourceLayerIdentifier = "elevation"
            contourLines.lineColor = NSExpression(forConstantValue: UIColor.brown.withAlphaComponent(0.6))
            contourLines.lineWidth = NSExpression(forConstantValue: 0.5)

            // Insert below labels
            if let firstSymbol = style.layers.first(where: { $0 is MLNSymbolStyleLayer }) {
                style.insertLayer(contourLines, below: firstSymbol)
            } else {
                style.addLayer(contourLines)
            }
        }
    }
}

#Preview {
    MapView(styleManager: MapStyleManager())
        .edgesIgnoringSafeArea(.all)
}
