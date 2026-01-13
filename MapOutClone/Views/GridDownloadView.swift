import CoreLocation
import SwiftUI

/// Full-screen view for grid-based map region selection and downloading.
/// Displays a map with a grid overlay where users can tap cells to select them for download.
struct GridDownloadView: View {
    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss

    // MARK: - Properties

    let styleManager: MapStyleManager
    let offlineManager: OfflineManaging
    let initialCenter: CLLocationCoordinate2D?
    let initialZoom: Double?

    // MARK: - State

    @State private var selectionManager: GridSelectionManager
    @State private var isDownloading = false
    @State private var downloadError: String?
    @State private var currentZoom: Double = 10

    // MARK: - Initialization

    init(
        styleManager: MapStyleManager,
        offlineManager: OfflineManaging,
        initialCenter: CLLocationCoordinate2D? = nil,
        initialZoom: Double? = nil
    ) {
        self.styleManager = styleManager
        self.offlineManager = offlineManager
        self.initialCenter = initialCenter
        self.initialZoom = initialZoom
        _selectionManager = State(initialValue: GridSelectionManager(offlineManager: offlineManager))
        _currentZoom = State(initialValue: initialZoom ?? 10)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                // Map with grid selection
                GridSelectionMapView(
                    styleManager: styleManager,
                    selectionManager: selectionManager,
                    offlineManager: offlineManager,
                    initialCenter: initialCenter,
                    initialZoom: initialZoom,
                    onZoomChanged: { zoom in
                        currentZoom = zoom
                    }
                )
                .ignoresSafeArea()

                // Top info bar
                VStack {
                    selectionInfoBar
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
            .navigationTitle("Download Areas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    downloadButton
                }
            }
        }
    }

    // MARK: - Info Bar

    private var selectionInfoBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Tap cells to select")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if selectionManager.selectedCellCount > 0 {
                    Text("\(selectionManager.selectedCellCount) cells selected")
                        .font(.headline)

                    Text(formatSize(selectionManager.totalEstimatedSize(style: styleManager.currentStyle)))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("No cells selected")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("Grid Level")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(gridLevelDescription)
                    .font(.subheadline)
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding()
    }

    private var gridLevelDescription: String {
        let gridZoom = GridCell.displayGridZoom(forMapZoom: currentZoom)
        switch gridZoom {
        case 8: return "XL (~150km)"
        case 9: return "L (~75km)"
        case 10: return "M (~35km)"
        case 11: return "S (~17km)"
        case 12: return "XS (~9km)"
        default: return "XXS (~4.5km)"
        }
    }

    // MARK: - Download Button

    private var downloadButton: some View {
        Button {
            Task { await downloadSelectedRegions() }
        } label: {
            if isDownloading {
                ProgressView()
            } else {
                Text("Download")
            }
        }
        .disabled(selectionManager.selectedCellCount == 0 || isDownloading)
    }

    // MARK: - Error Banner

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

    // MARK: - Download Action

    private func downloadSelectedRegions() async {
        let regions = selectionManager.regionsToDownload(style: styleManager.currentStyle)
        guard !regions.isEmpty else { return }

        isDownloading = true
        downloadError = nil

        do {
            // Download each region
            for region in regions {
                try await offlineManager.downloadRegion(region)
            }
            dismiss()
        } catch {
            downloadError = error.localizedDescription
            isDownloading = false
        }
    }

    // MARK: - Helpers

    private func formatSize(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

// MARK: - Clear Selection Button

extension GridDownloadView {
    private var clearSelectionButton: some View {
        Button {
            selectionManager.clearSelection()
        } label: {
            Text("Clear")
                .font(.caption)
        }
        .disabled(selectionManager.selectedCellCount == 0)
    }
}

#Preview {
    GridDownloadView(
        styleManager: MapStyleManager(),
        offlineManager: OfflineManager(),
        initialCenter: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
    )
}
