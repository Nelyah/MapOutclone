//
//  ContentView.swift
//  MapOutClone
//
//  Created by Chloé Dequeker on 2026-01-11.
//

import SwiftUI

struct ContentView: View {
    @State private var styleManager = MapStyleManager()
    @State private var showingStyleSheet = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            MapView(styleManager: styleManager)
                .edgesIgnoringSafeArea(.all)

            layerButton
                .padding(.top, 60)
                .padding(.trailing, 16)
        }
        .sheet(isPresented: $showingStyleSheet) {
            stylePickerSheet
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
