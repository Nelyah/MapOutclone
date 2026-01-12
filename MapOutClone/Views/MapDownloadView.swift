import CoreLocation
import MapLibre
import SwiftUI

/// Full-screen view for selecting and downloading a map region.
struct MapDownloadView: View {
    @Environment(\.dismiss) private var dismiss

    let styleManager: MapStyleManager
    let offlineManager: OfflineManaging
    let initialCenter: CLLocationCoordinate2D?

    @State private var selectedBounds: CoordinateBounds?
    @State private var estimatedSize: Int64 = 0
    @State private var isDownloading = false
    @State private var downloadError: String?
    @State private var regionName = ""

    private let maxZoom = Int(MapView.maxOfflineZoomLevel)

    var body: some View {
        NavigationStack {
            ZStack {
                // Map with selection overlay
                SelectionMapView(
                    styleManager: styleManager,
                    initialCenter: initialCenter,
                    onBoundsChanged: { bounds in
                        selectedBounds = bounds
                        updateSizeEstimate()
                    }
                )
                .ignoresSafeArea()

                // Top info bar
                VStack {
                    sizeInfoBar
                    Spacer()
                }

                // Error banner if present
                if let error = downloadError {
                    VStack {
                        Spacer()
                        errorBanner(error)
                            .padding(.bottom, 100)
                    }
                }
            }
            .navigationTitle("Download Area")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Download") {
                        Task { await downloadRegion() }
                    }
                    .disabled(selectedBounds == nil || isDownloading)
                }
            }
        }
    }

    private var sizeInfoBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Selected Area")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let bounds = selectedBounds {
                    Text(formatSize(estimatedSize))
                        .font(.headline)

                    Text("\(String(format: "%.0f", bounds.approximateAreaKm2)) km\u{00B2}")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Pan and zoom to select")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("Style")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(styleManager.currentStyle.displayName)
                    .font(.subheadline)
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding()
    }

    private func errorBanner(_ message: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
            Text(message)
                .font(.subheadline)
            Spacer()
            Button {
                downloadError = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.red.opacity(0.9), in: RoundedRectangle(cornerRadius: 10))
        .foregroundStyle(.white)
        .padding(.horizontal)
    }

    private func updateSizeEstimate() {
        guard let bounds = selectedBounds else {
            estimatedSize = 0
            return
        }
        estimatedSize = offlineManager.estimateSize(
            bounds: bounds,
            style: styleManager.currentStyle,
            maxZoom: maxZoom
        )
    }

    private func downloadRegion() async {
        guard let bounds = selectedBounds else { return }

        isDownloading = true
        downloadError = nil

        let region = OfflineRegion(
            name: generateRegionName(),
            style: styleManager.currentStyle,
            bounds: bounds,
            minZoom: Int(MapView.maxOnlineZoomLevel),
            maxZoom: maxZoom
        )

        do {
            try await offlineManager.downloadRegion(region)
            dismiss()
        } catch {
            downloadError = error.localizedDescription
            isDownloading = false
        }
    }

    private func generateRegionName() -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return "\(styleManager.currentStyle.displayName) - \(formatter.string(from: Date()))"
    }

    private func formatSize(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

// MARK: - Selection Map View

/// A map view specifically for region selection with a visible bounds indicator.
struct SelectionMapView: UIViewRepresentable {
    let styleManager: MapStyleManager
    let initialCenter: CLLocationCoordinate2D?
    let onBoundsChanged: (CoordinateBounds) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onBoundsChanged: onBoundsChanged)
    }

    func makeUIView(context: Context) -> MLNMapView {
        let mapView = MLNMapView()
        mapView.delegate = context.coordinator
        mapView.automaticallyAdjustsContentInset = false

        // Set initial position
        if let center = initialCenter {
            mapView.setCenter(center, zoomLevel: 12, animated: false)
        } else {
            mapView.setCenter(
                CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
                zoomLevel: 10,
                animated: false
            )
        }

        // Configure style
        configureStyle(mapView)

        // Add selection overlay
        context.coordinator.addSelectionOverlay(to: mapView)

        // Schedule initial bounds calculation after view is laid out
        DispatchQueue.main.async {
            context.coordinator.updateSelectionOverlay(on: mapView)
        }

        return mapView
    }

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        // Update selection overlay bounds
        context.coordinator.updateSelectionOverlay(on: mapView)
    }

    private func configureStyle(_ mapView: MLNMapView) {
        let style = styleManager.currentStyle

        if let styleURL = style.styleURL {
            mapView.styleURL = styleURL
        } else if let tileURLTemplate = style.tileURL {
            let rasterStyleJSON = createRasterStyleJSON(tileURLTemplate: tileURLTemplate)
            if let data = rasterStyleJSON.data(using: .utf8),
               let styleURL = saveStyleToTemporaryFile(data: data)
            {
                mapView.styleURL = styleURL
            }
        }
    }

    private func createRasterStyleJSON(tileURLTemplate: String) -> String {
        """
        {
            "version": 8,
            "name": "SelectionMapRaster",
            "sources": {
                "raster-tiles": {
                    "type": "raster",
                    "tiles": ["\(tileURLTemplate)"],
                    "tileSize": 256,
                    "minzoom": 0,
                    "maxzoom": 17
                }
            },
            "layers": [
                {
                    "id": "raster-layer",
                    "type": "raster",
                    "source": "raster-tiles",
                    "minzoom": 0,
                    "maxzoom": 22
                }
            ]
        }
        """
    }

    private func saveStyleToTemporaryFile(data: Data) -> URL? {
        let tempDir = FileManager.default.temporaryDirectory
        let styleURL = tempDir.appendingPathComponent("selection_raster_style.json")
        do {
            try data.write(to: styleURL, options: .atomic)
            return styleURL
        } catch {
            print("Failed to write style file: \(error)")
            return nil
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, MLNMapViewDelegate {
        let onBoundsChanged: (CoordinateBounds) -> Void
        private var selectionOverlay: UIView?
        private let overlayInset: CGFloat = 40

        init(onBoundsChanged: @escaping (CoordinateBounds) -> Void) {
            self.onBoundsChanged = onBoundsChanged
            super.init()
        }

        func addSelectionOverlay(to mapView: MLNMapView) {
            // Create a border view to show the selection area
            let overlay = UIView()
            overlay.backgroundColor = .clear
            overlay.layer.borderColor = UIColor.systemBlue.cgColor
            overlay.layer.borderWidth = 3
            overlay.layer.cornerRadius = 8
            overlay.isUserInteractionEnabled = false
            mapView.addSubview(overlay)
            selectionOverlay = overlay

            updateSelectionOverlay(on: mapView)
        }

        func updateSelectionOverlay(on mapView: MLNMapView) {
            guard let overlay = selectionOverlay else { return }

            // Skip if map view doesn't have valid dimensions yet
            guard mapView.bounds.width > 0, mapView.bounds.height > 0 else { return }

            let inset = overlayInset
            let frame = CGRect(
                x: inset,
                y: inset + 80, // Account for top bar
                width: mapView.bounds.width - (inset * 2),
                height: mapView.bounds.height - (inset * 2) - 80
            )

            // Skip if frame would be invalid
            guard frame.width > 0, frame.height > 0 else { return }

            overlay.frame = frame

            // Calculate bounds from the overlay frame
            let topLeft = mapView.convert(
                CGPoint(x: frame.minX, y: frame.minY),
                toCoordinateFrom: mapView
            )
            let bottomRight = mapView.convert(
                CGPoint(x: frame.maxX, y: frame.maxY),
                toCoordinateFrom: mapView
            )

            // Skip if coordinates are invalid (map not ready)
            // Also check for (0, 0) which indicates map style not loaded yet
            guard topLeft.latitude.isFinite,
                  topLeft.longitude.isFinite,
                  bottomRight.latitude.isFinite,
                  bottomRight.longitude.isFinite,
                  // BUGFIX: Also reject if coordinates are at (0, 0) - indicates map not ready
                  !(topLeft.latitude == 0 && topLeft.longitude == 0),
                  !(bottomRight.latitude == 0 && bottomRight.longitude == 0)
            else { return }

            // Validate bounds make sense (ne should be north/east of sw)
            guard topLeft.latitude > bottomRight.latitude,
                  bottomRight.longitude > topLeft.longitude
            else { return }

            let bounds = CoordinateBounds(
                southwest: CLLocationCoordinate2D(
                    latitude: bottomRight.latitude,
                    longitude: topLeft.longitude
                ),
                northeast: CLLocationCoordinate2D(
                    latitude: topLeft.latitude,
                    longitude: bottomRight.longitude
                )
            )

            onBoundsChanged(bounds)
        }

        func mapView(_ mapView: MLNMapView, regionDidChangeAnimated _: Bool) {
            updateSelectionOverlay(on: mapView)
        }

        func mapViewDidFinishLoadingMap(_ mapView: MLNMapView) {
            updateSelectionOverlay(on: mapView)
        }

        func mapViewDidFinishRenderingMap(_ mapView: MLNMapView, fullyRendered: Bool) {
            // Update bounds after map finishes rendering to ensure valid coordinates
            if fullyRendered {
                updateSelectionOverlay(on: mapView)
            }
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading _: MLNStyle) {
            // Also update when style finishes loading
            updateSelectionOverlay(on: mapView)
        }
    }
}

#Preview {
    MapDownloadView(
        styleManager: MapStyleManager(),
        offlineManager: OfflineManager(),
        initialCenter: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
    )
}
