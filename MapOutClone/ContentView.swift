//
//  ContentView.swift
//  MapOutClone
//
//  Created by Chloé Dequeker on 2026-01-11.
//

import CoreLocation
import os
import SwiftUI
import UIKit

/// Data needed to present the download sheet, capturing camera state at the moment of presentation.
struct DownloadSheetData: Identifiable {
    let id = UUID()
    let center: CLLocationCoordinate2D
    let zoom: Double
    /// Optional cell to pre-select in the download view (when user taps a grid cell).
    let preSelectedCell: GridCell?

    init(center: CLLocationCoordinate2D, zoom: Double, preSelectedCell: GridCell? = nil) {
        self.center = center
        self.zoom = zoom
        self.preSelectedCell = preSelectedCell
    }
}

struct ContentView: View {
    // MARK: - Dependencies (injected)

    /// Style manager - uses concrete type to preserve @Observable tracking.
    let styleManager: MapStyleManager
    /// Offline manager - uses concrete type to preserve @Observable tracking.
    let offlineManager: OfflineManager
    /// Repository for trail data shown from map taps.
    let trailRepository: TrailRepository

    // MARK: - State

    @State private var showingStyleSheet = false
    @State private var downloadSheetData: DownloadSheetData?
    @State private var showingRegionsSheet = false
    @State private var showingDeleteAllConfirmation = false
    @State private var currentMapCenter: CLLocationCoordinate2D?
    @State private var currentMapZoom: Double = 8
    @State private var selectedTrail: CachedTrail?
    @State private var exportError: String?
    @State private var showingExportError = false

    // MARK: - Initialization

    /// Creates a ContentView with injected dependencies.
    /// Uses concrete types to preserve SwiftUI's @Observable tracking.
    /// - Parameters:
    ///   - styleManager: Manager for map style selection
    ///   - offlineManager: Manager for offline region downloads
    ///   - trailRepository: Repository for cached trail lookups.
    init(
        styleManager: MapStyleManager,
        offlineManager: OfflineManager,
        trailRepository: TrailRepository = FileTrailRepository()
    ) {
        self.styleManager = styleManager
        self.offlineManager = offlineManager
        self.trailRepository = trailRepository
    }

    var body: some View {
        Group {
            if styleManager.isReady {
                mapContent
            } else {
                loadingView
            }
        }
        .task {
            await styleManager.prepareInitialStyle()
        }
    }

    /// The main map content shown when the style manager is ready.
    private var mapContent: some View {
        ZStack {
            MapView(
                styleManager: styleManager,
                offlineManager: offlineManager,
                trailRepository: trailRepository,
                selectedTrail: selectedTrail,
                onCameraChanged: { center, zoom in
                    currentMapCenter = center
                    currentMapZoom = zoom
                },
                onGridCellTapped: { cell in
                    // Enter download mode with the tapped cell pre-selected
                    downloadSheetData = DownloadSheetData(
                        center: cell.bounds.center,
                        zoom: currentMapZoom,
                        preSelectedCell: cell
                    )
                },
                onTrailTapped: { trail in
                    selectedTrail = trail
                },
                onMapTappedWithoutTrail: {
                    selectedTrail = nil
                }
            )
            .edgesIgnoringSafeArea(.all)

            // Floating buttons
            VStack {
                HStack {
                    Spacer()
                    VStack(spacing: 12) {
                        layerButton
                        downloadButton
                        if hasDownloadedRegions {
                            deleteAllButton
                        }
                        regionsButton
                    }
                }
                .padding(.top, 60)
                .padding(.trailing, 16)

                Spacer()

                // Combined download progress bar
                if offlineManager.activeDownloadCount > 0 {
                    CombinedDownloadProgressView(
                        progress: offlineManager.combinedProgress,
                        downloadedBytes: offlineManager.totalDownloadedBytes
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.3), value: offlineManager.activeDownloadCount)
        }
        .sheet(isPresented: $showingStyleSheet) {
            LayerToggleSheet(styleManager: styleManager)
                .presentationDetents([.medium, .large])
        }
        .fullScreenCover(item: $downloadSheetData) { data in
            GridDownloadView(
                styleManager: styleManager,
                offlineManager: offlineManager,
                initialCenter: data.center,
                initialZoom: data.zoom,
                preSelectedCell: data.preSelectedCell
            )
        }
        .sheet(isPresented: $showingRegionsSheet) {
            OfflineRegionsListView(offlineManager: offlineManager)
                .presentationDetents([.medium, .large])
        }
        .confirmationDialog(
            "Delete All Downloads",
            isPresented: $showingDeleteAllConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete All (\(formattedTotalSize))", role: .destructive) {
                Task {
                    do {
                        try await offlineManager.deleteAllRegions()
                    } catch {
                        AppLogger.offline.error("Failed to delete regions: \(error.localizedDescription)")
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "This will remove all \(offlineManager.regions.count) downloaded regions. " +
                    "This action cannot be undone."
            )
        }
        .sheet(item: $selectedTrail) { trail in
            TrailDetailSheet(trail: trail) {
                exportGPX(trail)
            }
            .presentationDetents([.height(160), .large])
            .presentationBackgroundInteraction(.enabled(upThrough: .height(160)))
            .presentationDragIndicator(.visible)
        }
        .alert("Export Failed", isPresented: $showingExportError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(exportError ?? "Unknown error")
        }
    }

    /// Loading view shown while preparing the initial style.
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading map...")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    /// Whether there are any downloaded or downloading regions.
    private var hasDownloadedRegions: Bool {
        !offlineManager.regions.isEmpty
    }

    /// Formatted total size of all downloaded regions.
    private var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: offlineManager.totalDownloadedSize, countStyle: .file)
    }

    private var layerButton: some View {
        Button {
            showingStyleSheet = true
        } label: {
            Image(systemName: "square.3.layers.3d")
                .font(.title2)
                .foregroundStyle(.primary)
                .padding(12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private var downloadButton: some View {
        Button {
            // Capture current camera position at moment of tap
            downloadSheetData = DownloadSheetData(
                center: currentMapCenter ?? MapConfig.defaultCenter,
                zoom: currentMapZoom
            )
        } label: {
            Image(systemName: "arrow.down.circle")
                .font(.title2)
                .foregroundStyle(.primary)
                .padding(12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private var regionsButton: some View {
        Button {
            showingRegionsSheet = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "map")
                    .font(.title2)
                    .foregroundStyle(.primary)
                    .padding(12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))

                // Badge showing download count
                if offlineManager.regions.count > 0 {
                    Text("\(offlineManager.regions.count)")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(.blue, in: Circle())
                        .offset(x: 4, y: -4)
                }
            }
        }
    }

    private var deleteAllButton: some View {
        Button {
            showingDeleteAllConfirmation = true
        } label: {
            VStack(spacing: 2) {
                Image(systemName: "trash")
                    .font(.title2)
                Text(formattedTotalSize)
                    .font(.caption2)
                    .fontWeight(.medium)
            }
            .foregroundStyle(.red)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    // MARK: - GPX Export

    /// Exports the trail as a GPX file and presents the share sheet.
    ///
    /// Uses the trail ID as filename to avoid filesystem issues with special characters.
    /// The temporary GPX file is cleaned up after the share sheet dismisses.
    /// Shows an error alert if the export fails.
    ///
    /// - Parameter trail: The trail to export.
    private func exportGPX(_ trail: CachedTrail) {
        let gpxData = GPXGenerator.generate(from: trail)
        let filename = "trail-\(trail.id).gpx"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)

        do {
            try gpxData.write(to: tempURL, options: .atomic)

            let activityVC = UIActivityViewController(activityItems: [tempURL], applicationActivities: nil)
            activityVC.completionWithItemsHandler = { _, _, _, _ in
                // Clean up the temporary GPX file after the share sheet dismisses
                try? FileManager.default.removeItem(at: tempURL)
            }
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let rootVC = windowScene.windows.first?.rootViewController
            {
                rootVC.present(activityVC, animated: true)
            }
        } catch {
            AppLogger.map.error("GPX export failed: \(error.localizedDescription)")
            exportError = "Failed to export trail: \(error.localizedDescription)"
            showingExportError = true
        }
    }
}

#Preview {
    let container = DIContainer.shared
    return ContentView(
        styleManager: container.styleManager,
        offlineManager: container.offlineManager
    )
}
