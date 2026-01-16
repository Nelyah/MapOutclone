//
//  ContentView.swift
//  MapOutClone
//
//  Created by Chloé Dequeker on 2026-01-11.
//

import CoreLocation
import SwiftUI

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
    /// Factory for resolving style URLs without exposing style internals.
    let styleProviderFactory: (MapStyle) -> StyleProviding

    // MARK: - State

    @State private var showingStyleSheet = false
    @State private var downloadSheetData: DownloadSheetData?
    @State private var showingRegionsSheet = false
    @State private var showingDeleteAllConfirmation = false
    @State private var currentMapCenter: CLLocationCoordinate2D?
    @State private var currentMapZoom: Double = 8

    // MARK: - Initialization

    /// Creates a ContentView with injected dependencies.
    /// Uses concrete types to preserve SwiftUI's @Observable tracking.
    /// - Parameters:
    ///   - styleManager: Manager for map style selection
    ///   - offlineManager: Manager for offline region downloads
    ///   - styleProviderFactory: Factory for creating style providers per map style
    init(
        styleManager: MapStyleManager,
        offlineManager: OfflineManager,
        styleProviderFactory: @escaping (MapStyle) -> StyleProviding
    ) {
        self.styleManager = styleManager
        self.offlineManager = offlineManager
        self.styleProviderFactory = styleProviderFactory
    }

    var body: some View {
        ZStack {
            MapView(
                styleManager: styleManager,
                offlineManager: offlineManager,
                styleProviderFactory: styleProviderFactory,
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
            stylePickerSheet
        }
        .fullScreenCover(item: $downloadSheetData) { data in
            GridDownloadView(
                styleManager: styleManager,
                offlineManager: offlineManager,
                styleProviderFactory: styleProviderFactory,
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
                    try? await offlineManager.deleteAllRegions()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "This will remove all \(offlineManager.regions.count) downloaded regions. " +
                    "This action cannot be undone."
            )
        }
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

    private var stylePickerSheet: some View {
        NavigationStack {
            List {
                ForEach(styleManager.availableStyles) { style in
                    Button {
                        styleManager.setStyle(style)
                        showingStyleSheet = false
                    } label: {
                        HStack {
                            Text(style.displayName)
                                .foregroundStyle(.primary)
                            Spacer()
                            if style == styleManager.currentStyle {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.blue)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Map Style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        showingStyleSheet = false
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

#Preview {
    let container = DIContainer.shared
    return ContentView(
        styleManager: container.styleManager,
        offlineManager: container.offlineManager,
        styleProviderFactory: container.styleProviderFactory
    )
}
