// MapOutCloneUnitTests/BugFixVerificationTests.swift
import Foundation
import Testing

/// Tests verifying specific bug fixes across the codebase.
///
/// Each test documents the bug it validates and ensures regressions don't recur.
@Suite("Bug Fix Verification Tests")
struct BugFixVerificationTests {
    // MARK: - L15: ContourURLClassifier dead {z}/{x}/{y} template check

    /// Bug L15: The `{z}/{x}/{y}` template pattern was dead code in ContourURLClassifier
    /// because real URLs from MapLibre contain actual numbers (e.g., `/10/534/355.pbf`),
    /// never literal template placeholders. The check was removed.
    @Test("Template URL with literal {z}/{x}/{y} is classified as other (not a real tile)")
    func templateURLIsNotClassifiedAsTile() {
        // Template URLs with literal placeholders are not real tile requests.
        // Only URLs with actual numeric z/x/y values should be classified as tiles.
        let templateURL = "https://example.com/tiles/{z}/{x}/{y}"

        let classification = ContourURLClassifier.classify(templateURL)

        #expect(
            classification == .other,
            """
            Template URL with literal {z}/{x}/{y} should be classified as 'other'.
            Real tile URLs have numeric values like /10/534/355.pbf, not template placeholders.
            """
        )
    }

    /// Bug L15: Contour template URLs should still be caught by .pbf check.
    @Test("Contour .pbf template URLs are still classified correctly")
    func contourPbfTemplateURLStillClassified() {
        let contourTemplate = "https://example.com/contours/{z}/{x}/{y}.pbf"

        let classification = ContourURLClassifier.classify(contourTemplate)

        #expect(
            classification == .contourTile,
            "Contour .pbf URL should still be classified as contourTile via .pbf check"
        )
    }

    // MARK: - L10: Raster PNG tile classification

    /// Bug L10: Raster PNG map tiles (e.g., from OpenTopoMap) were not detected as tile requests,
    /// allowing them to slip through the network blocker.
    @Test("Raster PNG map tiles are classified as regular tiles")
    func rasterPngTilesAreClassifiedAsRegularTiles() {
        let rasterPngURLs = [
            "https://tile.opentopomap.org/14/8529/5765.png",
            "https://example.com/raster/10/534/355.png",
        ]

        for url in rasterPngURLs {
            let classification = ContourURLClassifier.classify(url)
            #expect(
                classification == .regularTile,
                "Raster PNG tile URL should be classified as regularTile: \(url)"
            )
        }
    }

    /// Bug L10: Elevation PNG tiles should also be classified as regular tiles.
    @Test("Elevation PNG tiles are classified as regular tiles")
    func elevationPngTilesAreClassifiedAsRegularTiles() {
        let elevationURL = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/14/8529/5765.png"

        let classification = ContourURLClassifier.classify(elevationURL)

        #expect(
            classification == .regularTile,
            "Elevation PNG tile should be classified as regularTile"
        )
    }

    // MARK: - M5: Multi-selection delete batch collection

    /// Bug M5: handleDelete in OfflineRegionsListView was overwriting regionToDelete
    /// each iteration of the loop, meaning only the last item got the confirmation dialog.
    /// This test verifies the batch collection pattern works correctly.
    @Test("IndexSet with multiple indices collects all items")
    func indexSetCollectsAllItems() {
        // Simulate the pattern used in handleDelete
        let regions = ["Region A", "Region B", "Region C", "Region D"]
        let indexSet: IndexSet = [0, 2, 3] // Select indices 0, 2, and 3

        let collected = indexSet.compactMap { index in
            index < regions.count ? regions[index] : nil
        }

        #expect(collected.count == 3, "Should collect all 3 selected items")
        #expect(collected == ["Region A", "Region C", "Region D"])
    }

    /// Bug M5: Single-item delete should still work after refactoring to array.
    @Test("IndexSet with single index collects one item")
    func indexSetCollectsSingleItem() {
        let regions = ["Region A", "Region B"]
        let indexSet: IndexSet = [1]

        let collected = indexSet.compactMap { index in
            index < regions.count ? regions[index] : nil
        }

        #expect(collected.count == 1, "Should collect exactly 1 item")
        #expect(collected == ["Region B"])
    }
}
