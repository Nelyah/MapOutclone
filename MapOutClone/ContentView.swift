//
//  ContentView.swift
//  MapOutClone
//
//  Created by Chloé Dequeker on 2026-01-11.
//

import CoreLocation
import SwiftUI

struct ContentView: View {
    @State private var styleManager = MapStyleManager()
    @State private var offlineManager = OfflineManager()
    @State private var showingStyleSheet = false
    @State private var showingDownloadSheet = false
    @State private var showingRegionsSheet = false
    @State private var showingDownloadPrompt = false
    @State private var downloadPromptCenter: CLLocationCoordinate2D?

    var body: some View {
        ZStack {
            MapView(
                styleManager: styleManager,
                offlineManager: offlineManager,
                onZoomLimitReached: { center in
                    downloadPromptCenter = center
                    showingDownloadPrompt = true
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
                            showingDownloadSheet = true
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
        .fullScreenCover(isPresented: $showingDownloadSheet) {
            MapDownloadView(
                styleManager: styleManager,
                offlineManager: offlineManager,
                initialCenter: downloadPromptCenter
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
            showingDownloadSheet = true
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
