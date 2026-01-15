import Foundation

/// Mock implementation of NetworkBlockingPolicy for unit tests.
/// Allows testing code that controls network blocking without requiring MapLibre.
final class MockNetworkBlockingPolicy: NetworkBlockingPolicy {
    /// Tracks how many times isBlockingEnabled was set.
    private(set) var setBlockingEnabledCallCount: Int = 0

    /// Records the last value set on isBlockingEnabled.
    private(set) var lastBlockingEnabledValue: Bool?

    /// Whether network blocking is currently enabled.
    var isBlockingEnabled: Bool = true {
        didSet {
            setBlockingEnabledCallCount += 1
            lastBlockingEnabledValue = isBlockingEnabled
        }
    }
}

extension MockNetworkBlockingPolicy {
    /// Convenience property to check if blocking was ever toggled.
    var wasToggled: Bool {
        setBlockingEnabledCallCount > 0
    }
}
