import Foundation
import Testing

/// Unit tests for inactive-pack resume decisions in OfflineManager.
@Suite("OfflineManager Sync Decision Tests")
struct OfflineManagerSyncDecisionTests {
    @Test("Undecodable pack context is skipped during resume decision")
    func undecodablePackContextIsSkipped() {
        let decision = OfflinePackContextResumeDecider.resumeDecision(for: Data("not-json".utf8))

        #expect(decision == .skipUndecodableContext)
    }

    @Test("Decodable pack context produces resume decision with decoded region")
    func decodablePackContextProducesResumeDecision() throws {
        let region = OfflineRegion(
            name: "Test Region",
            style: .standard,
            bounds: CoordinateBounds(
                southwest: .init(latitude: 46.0, longitude: 7.0),
                northeast: .init(latitude: 47.0, longitude: 8.0)
            ),
            state: .pending
        )
        let context = try JSONEncoder().encode(region)

        let decision = OfflinePackContextResumeDecider.resumeDecision(for: context)

        #expect(decision == .resume(region))
    }
}
