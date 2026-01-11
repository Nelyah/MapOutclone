import SwiftUI

/// A floating card that prompts users to download an area for detailed maps.
/// Shown when the user attempts to zoom past the online limit.
struct DownloadPromptView: View {
    let onDownloadTapped: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.blue)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Detailed Maps")
                        .font(.headline)
                    Text("Download this area for higher zoom levels")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
            }

            Button {
                onDownloadTapped()
            } label: {
                Text("Download Area")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(.blue)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        .padding(.horizontal)
    }
}

#Preview {
    ZStack {
        Color.gray.opacity(0.3)
            .ignoresSafeArea()

        VStack {
            Spacer()
            DownloadPromptView(
                onDownloadTapped: { print("Download tapped") },
                onDismiss: { print("Dismissed") }
            )
            .padding(.bottom, 40)
        }
    }
}
