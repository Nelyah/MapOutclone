import SwiftUI

/// A reusable error banner view that displays an error message with a dismiss button.
///
/// Use this component to show dismissable error messages in a consistent style
/// across the app.
struct ErrorBannerView: View {
    /// The error message to display.
    let message: String

    /// Callback invoked when the user taps the dismiss button.
    let onDismiss: () -> Void

    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
            Text(message)
                .font(.subheadline)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.red.opacity(0.9), in: RoundedRectangle(cornerRadius: 10))
        .foregroundStyle(.white)
        .padding(.horizontal)
    }
}

#Preview("Error Banner") {
    VStack {
        ErrorBannerView(message: "Download failed. Please try again.") {
            print("Dismissed")
        }
        Spacer()
    }
    .padding(.top)
}
