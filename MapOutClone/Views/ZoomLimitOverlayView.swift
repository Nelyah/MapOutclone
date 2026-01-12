import SwiftUI

/// An overlay that shows a grey grid pattern when the zoom limit is reached.
/// This indicates to users that they need to download the area for higher detail.
struct ZoomLimitOverlayView: View {
    var body: some View {
        ZStack {
            // Semi-transparent grey background
            Color.gray.opacity(0.2)

            // Grid pattern using Canvas
            Canvas { context, size in
                let gridSize: CGFloat = 60
                let lineWidth: CGFloat = 1

                // Draw vertical lines
                for xPosition in stride(from: 0, to: size.width, by: gridSize) {
                    var path = Path()
                    path.move(to: CGPoint(x: xPosition, y: 0))
                    path.addLine(to: CGPoint(x: xPosition, y: size.height))
                    context.stroke(path, with: .color(.gray.opacity(0.4)), lineWidth: lineWidth)
                }

                // Draw horizontal lines
                for yPosition in stride(from: 0, to: size.height, by: gridSize) {
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: yPosition))
                    path.addLine(to: CGPoint(x: size.width, y: yPosition))
                    context.stroke(path, with: .color(.gray.opacity(0.4)), lineWidth: lineWidth)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false) // Allow map interaction through overlay
    }
}

#Preview {
    ZStack {
        Color.blue
        ZoomLimitOverlayView()
    }
}
