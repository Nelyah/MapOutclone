import Foundation

/// Protocol for controlling network blocking during offline map operations.
///
/// This abstracts the network blocking mechanism to enable:
/// - Dependency injection for testability
/// - Decoupling ViewModels from the concrete blocking implementation
protocol NetworkBlockingPolicy {
    /// Whether network blocking is currently enabled.
    ///
    /// When `true`, tile requests are blocked (offline-only mode).
    /// When `false`, all network requests are allowed (download mode).
    var isBlockingEnabled: Bool { get set }
}
