import Foundation

/// Adapts MapStyleResolver into the StyleProviding protocol.
struct MapStyleResolverStyleProvider: StyleProviding {
    private let style: MapStyle
    private let context: StyleResolutionContext

    /// Creates a style provider backed by MapStyleResolver.
    init(style: MapStyle, context: StyleResolutionContext) {
        self.style = style
        self.context = context
    }

    /// Returns the resolved style URL for the configured style and context.
    func currentStyleURL() throws -> URL {
        try MapStyleResolver.resolveStyleURL(for: style, context: context)
    }
}
