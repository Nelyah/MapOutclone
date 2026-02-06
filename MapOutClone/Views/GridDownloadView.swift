import CoreLocation
import os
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
    let initialCenter: CLLocationCoordinate2D?
    let initialZoom: Double?
    /// Optional cell to pre-select when the view appears (when user taps a grid cell).
    let preSelectedCell: GridCell?

    // MARK: - State

    @State private var selectionManager: GridSelectionManager
    @State private var downloadError: String?
    @State private var currentZoom: Double = 10
    @State private var hasAppliedPreSelection = false

    /// Whether any downloads are currently active, derived from offlineManager state.
    private var isDownloading: Bool {
        offlineManager.activeDownloadCount > 0
    }

    /// Maximum number of concurrent region downloads.
    private let maxConcurrentDownloads = 5

    // MARK: - Initialization

    /// Creates a grid download view with injected dependencies.
    init(
        styleManager: MapStyleManager,
        offlineManager: OfflineManager,
        initialCenter: CLLocationCoordinate2D? = nil,
        initialZoom: Double? = nil,
        preSelectedCell: GridCell? = nil
    ) {
        self.styleManager = styleManager
        self.offlineManager = offlineManager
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
            .onDisappear {
                // Only disable download mode if no downloads are in progress.
                // Active downloads need network access to complete.
                if offlineManager.activeDownloadCount == 0 {
                    offlineManager.isDownloadModeEnabled = false
                }
                // Note: If downloads are still in progress, download mode remains enabled.
                // OfflineManager.disableDownloadModeIfComplete() handles disabling
                // when all downloads complete via the pack progress observer.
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

    /// Downloads all selected regions in parallel with a concurrency limit.
    /// Individual failures are logged but do not cancel remaining downloads.
    private func downloadSelectedRegions() async {
        let regions = selectionManager.regionsToDownload(style: styleManager.currentStyle)
        guard !regions.isEmpty else { return }

        downloadError = nil
        offlineManager.isDownloadModeEnabled = true

        // Download regions in parallel with concurrency limit.
        // Uses non-throwing task group since errors are caught per-task
        // to prevent one failure from cancelling all remaining downloads.
        await withTaskGroup(of: String?.self) { group in
            var iterator = regions.makeIterator()
            var activeCount = 0

            // Start initial batch up to limit
            while activeCount < maxConcurrentDownloads, let region = iterator.next() {
                group.addTask {
                    do {
                        try await self.offlineManager.downloadRegion(region)
                        return nil
                    } catch {
                        AppLogger.offline.error("Download failed for \(region.name): \(error.localizedDescription)")
                        return "Failed to download \(region.name): \(error.localizedDescription)"
                    }
                }
                activeCount += 1
            }

            // As tasks complete, start new ones and collect errors
            var errors: [String] = []
            for await errorMessage in group {
                if let errorMessage {
                    errors.append(errorMessage)
                }
                if let region = iterator.next() {
                    group.addTask {
                        do {
                            try await self.offlineManager.downloadRegion(region)
                            return nil
                        } catch {
                            AppLogger.offline.error("Download failed for \(region.name): \(error.localizedDescription)")
                            return "Failed to download \(region.name): \(error.localizedDescription)"
                        }
                    }
                }
            }

            if !errors.isEmpty {
                downloadError = errors.joined(separator: "\n")
            }
        }

        // Dismiss if no errors occurred
        if downloadError == nil {
            dismiss()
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
        initialCenter: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
    )
}
