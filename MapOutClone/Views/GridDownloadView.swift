import CoreLocation
import SwiftUI

/// Full-screen view for grid-based map region selection and downloading.
/// Displays a map with a grid overlay where users can tap cells to select them for download.
struct GridDownloadView: View {
    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss

    // MARK: - Properties

    /// Style manager - uses concrete type to preserve @Observable tracking.
    let styleManager: MapStyleManager
    /// Offline manager - uses concrete type to preserve @Observable tracking.
    let offlineManager: OfflineManager
    /// Factory for resolving style URLs without exposing style internals.
    let styleProviderFactory: (MapStyle) -> StyleProviding
    let initialCenter: CLLocationCoordinate2D?
    let initialZoom: Double?
    /// Optional cell to pre-select when the view appears (when user taps a grid cell).
    let preSelectedCell: GridCell?

    // MARK: - State

    @State private var selectionManager: GridSelectionManager
    @State private var isDownloading = false
    @State private var downloadError: String?
    @State private var currentZoom: Double = 10
    @State private var hasAppliedPreSelection = false

    // MARK: - Initialization

    /// Creates a grid download view with injected dependencies.
    init(
        styleManager: MapStyleManager,
        offlineManager: OfflineManager,
        styleProviderFactory: @escaping (MapStyle) -> StyleProviding,
        initialCenter: CLLocationCoordinate2D? = nil,
        initialZoom: Double? = nil,
        preSelectedCell: GridCell? = nil
    ) {
        self.styleManager = styleManager
        self.offlineManager = offlineManager
        self.styleProviderFactory = styleProviderFactory
        self.initialCenter = initialCenter
        self.initialZoom = initialZoom
        self.preSelectedCell = preSelectedCell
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
                    styleProviderFactory: styleProviderFactory,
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
                        ErrorBannerView(message: error) {
                            downloadError = nil
                        }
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
            .task {
                // Apply pre-selection if provided (only once)
                if let cell = preSelectedCell, !hasAppliedPreSelection {
                    hasAppliedPreSelection = true
                    selectionManager.selectCell(cell)
                }
            }
            .onAppear {
                // Enable download mode when this view appears
                offlineManager.isDownloadModeEnabled = true
            }
            .onDisappear {
                // Only disable download mode if no downloads are in progress.
                // Active downloads need network access to complete.
                if offlineManager.activeDownloadCount == 0 {
                    offlineManager.isDownloadModeEnabled = false
                }
                // Note: Download mode will be disabled when all downloads complete
                // via the progress observer in OfflineManager.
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

                    Text(selectionManager.totalEstimatedSize(style: styleManager.currentStyle).formattedFileSize)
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
    let container = DIContainer.shared
    return GridDownloadView(
        styleManager: container.styleManager,
        offlineManager: container.offlineManager,
        styleProviderFactory: container.styleProviderFactory,
        initialCenter: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
    )
}
