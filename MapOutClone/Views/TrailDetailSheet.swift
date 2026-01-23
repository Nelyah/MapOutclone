import SwiftUI

/// Sheet displaying trail details with GPX export capability.
///
/// Shows trail metadata including name, distance, supported activity types,
/// and additional OSM tags like surface and width when available.
struct TrailDetailSheet: View {
    /// The trail to display details for.
    let trail: CachedTrail

    /// Callback invoked when user taps the Export GPX button.
    let onExportGPX: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Name", value: trail.name ?? "Unnamed trail")
                    LabeledContent("Distance", value: formatDistance(trail.distance))
                    LabeledContent("Type", value: trailType)
                }

                if let tags = trail.tags, !tags.isEmpty {
                    Section("Details") {
                        if let surface = tags["surface"] {
                            LabeledContent("Surface", value: surface.capitalized)
                        }
                        if let width = tags["width"] {
                            LabeledContent("Width", value: width)
                        }
                    }
                }

                Section {
                    Button(action: onExportGPX) {
                        Label("Export GPX", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .navigationTitle("Trail Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    /// Formatted string of supported activity types for this trail.
    private var trailType: String {
        var types: [String] = []
        if trail.supportsHiking { types.append("Hiking") }
        if trail.supportsCycling { types.append("Cycling") }
        if trail.supportsHorse { types.append("Horse") }
        if trail.supportsSki { types.append("Ski") }
        return types.isEmpty ? "Unknown" : types.joined(separator: ", ")
    }

    /// Formats distance in meters to a human-readable string.
    ///
    /// - Parameter meters: Distance in meters.
    /// - Returns: Formatted string with km for distances >= 1000m, otherwise meters.
    private func formatDistance(_ meters: Double) -> String {
        if meters >= 1000 {
            String(format: "%.1f km", meters / 1000)
        } else {
            String(format: "%.0f m", meters)
        }
    }
}

#Preview {
    TrailDetailSheet(
        trail: CachedTrail(
            id: 12345,
            isRelation: false,
            name: "Mountain Loop Trail",
            geometry: [
                Coordinate(lat: 47.6062, lon: -122.3321),
                Coordinate(lat: 47.6072, lon: -122.3331),
                Coordinate(lat: 47.6082, lon: -122.3341),
            ],
            bounds: CoordinateBounds(
                southwest: .init(latitude: 47.6062, longitude: -122.3341),
                northeast: .init(latitude: 47.6082, longitude: -122.3321)
            ),
            supportsHiking: true,
            supportsCycling: true,
            supportsHorse: false,
            supportsSki: false,
            tags: ["surface": "gravel", "width": "2m"]
        ),
        onExportGPX: {}
    )
}
