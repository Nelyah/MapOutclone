import SwiftUI

/// Bottom sheet for toggling map base style and overlay layers.
struct LayerToggleSheet: View {
    @Bindable var styleManager: MapStyleManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                baseMapSection
                overlaysSection
                trailsSection
            }
            .navigationTitle("Map Layers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    // MARK: - Sections

    private var baseMapSection: some View {
        Section("Base Map") {
            Picker("Style", selection: styleBinding) {
                ForEach(styleManager.availableStyles) { style in
                    Text(style.displayName).tag(style)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    /// Binding to currentStyle that uses the setStyle method for writes.
    private var styleBinding: Binding<MapStyle> {
        Binding(
            get: { styleManager.currentStyle },
            set: { styleManager.setStyle($0) }
        )
    }

    private var overlaysSection: some View {
        Section("Overlays") {
            Toggle("Contour Lines", isOn: $styleManager.layerConfiguration.contoursEnabled)
        }
    }

    private var trailsSection: some View {
        Section("Trails") {
            Toggle("Hiking", isOn: $styleManager.layerConfiguration.hikingTrailsEnabled)
            Toggle("Cycling", isOn: $styleManager.layerConfiguration.cyclingTrailsEnabled)
            Toggle("Horse", isOn: $styleManager.layerConfiguration.horseTrailsEnabled)
            Toggle("Ski", isOn: $styleManager.layerConfiguration.skiTrailsEnabled)
        }
    }
}

#Preview {
    LayerToggleSheet(styleManager: DIContainer.shared.styleManager)
}
