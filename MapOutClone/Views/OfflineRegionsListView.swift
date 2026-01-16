import os
import SwiftUI

/// View for managing downloaded offline regions.
struct OfflineRegionsListView: View {
    @Environment(\.dismiss) private var dismiss

    /// Offline manager - uses concrete type to preserve @Observable tracking.
    let offlineManager: OfflineManager
    let onRegionSelected: ((OfflineRegion) -> Void)?

    @State private var regionToDelete: OfflineRegion?
    @State private var showDeleteConfirmation = false
    @State private var showDeleteAllConfirmation = false
    @State private var isDeletingAll = false

    init(
        offlineManager: OfflineManager,
        onRegionSelected: ((OfflineRegion) -> Void)? = nil
    ) {
        self.offlineManager = offlineManager
        self.onRegionSelected = onRegionSelected
    }

    var body: some View {
        NavigationStack {
            Group {
                if offlineManager.regions.isEmpty {
                    emptyStateView
                } else {
                    regionsList
                }
            }
            .navigationTitle("Downloaded Maps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !offlineManager.regions.isEmpty {
                        Button(role: .destructive) {
                            showDeleteAllConfirmation = true
                        } label: {
                            if isDeletingAll {
                                ProgressView()
                            } else {
                                Text("Delete All")
                                    .foregroundStyle(.red)
                            }
                        }
                        .disabled(isDeletingAll)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .confirmationDialog(
                "Delete Region",
                isPresented: $showDeleteConfirmation,
                presenting: regionToDelete
            ) { region in
                Button("Delete \"\(region.name)\"", role: .destructive) {
                    Task { await deleteRegion(region) }
                }
                Button("Cancel", role: .cancel) {
                    regionToDelete = nil
                }
            } message: { region in
                Text("This will remove \(region.formattedSize) of downloaded map data.")
            }
            .confirmationDialog(
                "Delete All Downloads",
                isPresented: $showDeleteAllConfirmation
            ) {
                Button("Delete All (\(offlineManager.regions.count) regions)", role: .destructive) {
                    Task { await deleteAllRegions() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will remove all downloaded map data. This action cannot be undone.")
            }
        }
    }

    private var emptyStateView: some View {
        ContentUnavailableView {
            Label("No Downloaded Maps", systemImage: "map")
        } description: {
            Text("Downloaded map regions will appear here.")
        }
    }

    private var regionsList: some View {
        List {
            ForEach(groupedRegions.keys.sorted(by: { $0.rawValue < $1.rawValue }), id: \.self) { style in
                Section(style.displayName) {
                    ForEach(groupedRegions[style] ?? []) { region in
                        regionRow(region)
                    }
                    .onDelete { indexSet in
                        handleDelete(at: indexSet, for: style)
                    }
                }
            }
        }
    }

    private var groupedRegions: [MapStyle: [OfflineRegion]] {
        Dictionary(grouping: offlineManager.regions, by: { $0.style })
    }

    private func regionRow(_ region: OfflineRegion) -> some View {
        Button {
            onRegionSelected?(region)
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(region.name)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    HStack(spacing: 8) {
                        Text(region.formattedSize)
                        Text("Zoom \(region.minZoom)-\(region.maxZoom)")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    Text(formatDate(region.createdAt))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                statusIndicator(for: region)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                regionToDelete = region
                showDeleteConfirmation = true
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private func statusIndicator(for region: OfflineRegion) -> some View {
        switch region.state {
        case .pending:
            Image(systemName: "clock")
                .foregroundStyle(.orange)
        case .downloading:
            ProgressView(value: region.downloadProgress)
                .progressViewStyle(.circular)
                .frame(width: 24, height: 24)
        case .complete:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .failed:
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(.red)
        }
    }

    private func handleDelete(at indexSet: IndexSet, for style: MapStyle) {
        guard let regions = groupedRegions[style] else { return }
        for index in indexSet {
            let region = regions[index]
            regionToDelete = region
            showDeleteConfirmation = true
        }
    }

    private func deleteRegion(_ region: OfflineRegion) async {
        do {
            try await offlineManager.deleteRegion(region)
        } catch {
            AppLogger.offline.error("Failed to delete region: \(error.localizedDescription)")
        }
        regionToDelete = nil
    }

    /// Deletes all downloaded regions.
    private func deleteAllRegions() async {
        isDeletingAll = true
        // Copy the regions array to avoid mutation during iteration
        let regionsToDelete = offlineManager.regions
        for region in regionsToDelete {
            do {
                try await offlineManager.deleteRegion(region)
            } catch {
                AppLogger.offline.error("Failed to delete region \(region.name): \(error.localizedDescription)")
            }
        }
        isDeletingAll = false
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

#Preview("With Regions") {
    let manager = DIContainer.shared.offlineManager
    return OfflineRegionsListView(offlineManager: manager)
}

#Preview("Empty") {
    // Create a mock empty manager
    let manager = DIContainer.shared.offlineManager
    return OfflineRegionsListView(offlineManager: manager)
}
