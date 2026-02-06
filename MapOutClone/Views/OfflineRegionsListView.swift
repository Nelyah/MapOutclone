import os
import SwiftUI

/// View for managing downloaded offline regions.
struct OfflineRegionsListView: View {
    @Environment(\.dismiss) private var dismiss

    /// Offline manager - uses concrete type to preserve @Observable tracking.
    let offlineManager: OfflineManager
    let onRegionSelected: ((OfflineRegion) -> Void)?

    @State private var regionsToDelete: [OfflineRegion] = []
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
                isPresented: $showDeleteConfirmation
            ) {
                if regionsToDelete.count == 1, let region = regionsToDelete.first {
                    Button("Delete \"\(region.name)\"", role: .destructive) {
                        Task { await deleteRegions(regionsToDelete) }
                    }
                } else {
                    Button("Delete \(regionsToDelete.count) regions", role: .destructive) {
                        Task { await deleteRegions(regionsToDelete) }
                    }
                }
                Button("Cancel", role: .cancel) {
                    regionsToDelete = []
                }
            } message: {
                if regionsToDelete.count == 1, let region = regionsToDelete.first {
                    Text("This will remove \(region.formattedSize) of downloaded map data.")
                } else {
                    let names = regionsToDelete.map(\.name).joined(separator: ", ")
                    Text("This will remove \(regionsToDelete.count) regions: \(names).")
                }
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
                regionsToDelete = [region]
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

    /// Handles deletion of selected regions from a sectioned list.
    /// Collects all regions at the given indices and presents a batch confirmation.
    private func handleDelete(at indexSet: IndexSet, for style: MapStyle) {
        guard let regions = groupedRegions[style] else { return }
        regionsToDelete = indexSet.compactMap { index in
            index < regions.count ? regions[index] : nil
        }
        guard !regionsToDelete.isEmpty else { return }
        showDeleteConfirmation = true
    }

    /// Deletes the given regions sequentially.
    /// - Parameter regions: The regions to delete.
    private func deleteRegions(_ regions: [OfflineRegion]) async {
        for region in regions {
            do {
                try await offlineManager.deleteRegion(region)
            } catch {
                AppLogger.offline.error("Failed to delete region \(region.name): \(error.localizedDescription)")
            }
        }
        regionsToDelete = []
    }

    /// Deletes all downloaded regions.
    private func deleteAllRegions() async {
        isDeletingAll = true
        do {
            try await offlineManager.deleteAllRegions()
        } catch {
            AppLogger.offline.error("Failed to delete all regions: \(error.localizedDescription)")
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
