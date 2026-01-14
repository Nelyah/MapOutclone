import SwiftUI

/// A floating progress bar that shows combined download progress across all active downloads.
struct CombinedDownloadProgressView: View {
    let progress: Double
    let downloadedBytes: Int64

    var body: some View {
        VStack(spacing: 8) {
            ProgressView(value: progress)
                .progressViewStyle(.linear)
                .tint(.blue)

            HStack {
                Text("\(Int(progress * 100))%")
                    .font(.caption)
                    .fontWeight(.medium)

                Spacer()

                Text(formatBytes(downloadedBytes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
    }

    /// Formats bytes into a human-readable string.
    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

#Preview("25% Progress") {
    CombinedDownloadProgressView(progress: 0.25, downloadedBytes: 12_500_000)
        .padding()
        .background(Color.gray.opacity(0.2))
}

#Preview("75% Progress") {
    CombinedDownloadProgressView(progress: 0.75, downloadedBytes: 75_000_000)
        .padding()
        .background(Color.gray.opacity(0.2))
}
