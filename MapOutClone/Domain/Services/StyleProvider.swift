import Foundation

/// Resolves the current style URL while owning contour configuration and offline policy.
struct StyleProvider: StyleProviding {
    private let style: MapStyle
    private let contourEnabled: Bool
    private let offlineStatusProvider: OfflineStyleStatusProviding
    private let contourProvider: ContourTileProviding?
    private let onlineStyleURLProvider: () throws -> URL

    /// Creates a style provider with explicit offline status and contour configuration.
    init(
        style: MapStyle,
        contourEnabled: Bool,
        offlineStatusProvider: OfflineStyleStatusProviding,
        contourProvider: ContourTileProviding?,
        onlineStyleURLProvider: @escaping () throws -> URL
    ) {
        self.style = style
        self.contourEnabled = contourEnabled
        self.offlineStatusProvider = offlineStatusProvider
        self.contourProvider = contourProvider
        self.onlineStyleURLProvider = onlineStyleURLProvider
    }

    /// Returns the resolved URL for the current style based on offline availability policy.
    func currentStyleURL() throws -> URL {
        switch offlineStatusProvider.offlineStyleStatus() {
        case let .available(url):
            url
        case .missing:
            try onlineStyleURLProvider()
        case .invalid:
            try offlineStatusProvider.regenerateOfflineStyle()
        }
    }
}
