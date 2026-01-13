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
}

struct ContentView: View {
    @State private var styleManager = MapStyleManager()
    @State private var offlineManager = OfflineManager()
    @State private var showingStyleSheet = false
    @State private var downloadSheetData: DownloadSheetData?
    @State private var showingRegionsSheet = false
    @State private var showingDownloadPrompt = false
    @State private var currentMapCenter: CLLocationCoordinate2D?
    @State private var currentMapZoom: Double = 8

    var body: some View {
        ZStack {
            MapView(
                styleManager: styleManager,
                offlineManager: offlineManager,
                onZoomLimitReached: { _ in
                    // Just show the prompt; current position is already tracked via onCameraChanged
                    showingDownloadPrompt = true
                },
                onCameraChanged: { center, zoom in
                    currentMapCenter = center
                    currentMapZoom = zoom
                }
            )
            .edgesIgnoringSafeArea(.all)

            // Grey grid overlay when at zoom limit
            if showingDownloadPrompt {
                ZoomLimitOverlayView()
                    .transition(.opacity)
            }

            // Floating buttons
            VStack {
                HStack {
                    Spacer()
                    VStack(spacing: 12) {
                        layerButton
                        downloadButton
                        regionsButton
                    }
                }
                .padding(.top, 60)
                .padding(.trailing, 16)

                Spacer()

                // Download prompt
                if showingDownloadPrompt {
                    DownloadPromptView(
                        onDownloadTapped: {
                            showingDownloadPrompt = false
                            // Capture current camera position at moment of tap
                            downloadSheetData = DownloadSheetData(
                                center: currentMapCenter ?? CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
                                zoom: currentMapZoom
                            )
                        },
                        onDismiss: {
                            showingDownloadPrompt = false
                        }
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, 40)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: showingDownloadPrompt)
        }
        .sheet(isPresented: $showingStyleSheet) {
            stylePickerSheet
        }
        .fullScreenCover(item: $downloadSheetData) { data in
            GridDownloadView(
                styleManager: styleManager,
                offlineManager: offlineManager,
                initialCenter: data.center,
                initialZoom: data.zoom
            )
        }
        .sheet(isPresented: $showingRegionsSheet) {
            OfflineRegionsListView(offlineManager: offlineManager)
                .presentationDetents([.medium, .large])
        }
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
                center: currentMapCenter ?? CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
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
    ContentView()
}
