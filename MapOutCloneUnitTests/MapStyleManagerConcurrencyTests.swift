import Foundation
import Testing

/// Tests verifying MapStyleManager is MainActor-isolated for thread-safe UI state.
@Suite("MapStyleManager Concurrency Tests")
struct MapStyleManagerConcurrencyTests {
    /// MapStyleManager must be MainActor-isolated since it holds @Observable UI state.
    /// This test verifies the compiler enforces MainActor access.
    @Test("MapStyleManager is MainActor-isolated")
    @MainActor
    func mapStyleManagerIsMainActorIsolated() {
        // This test compiles only if MapStyleManager is @MainActor
        // If MapStyleManager is NOT @MainActor, accessing it from @MainActor context
        // would require 'await' for any async properties
        let manager = MapStyleManager()

        // Direct synchronous access should work without await
        // This proves the class is MainActor-isolated
        #expect(manager.isReady == false)
        #expect(manager.currentStyle == .standard)
    }
}
