import Foundation
import Testing

@testable import MapOutClone

@Suite("MapStyle Tests")
struct MapStyleTests {
    // MARK: - Tile URL Tests

    @Test("Terrain style has tile URL")
    func terrainStyleHasTileURL() {
        #expect(MapStyle.terrain.tileURL != nil)
    }

    @Test("Standard style does not have tile URL")
    func standardStyleDoesNotHaveTileURL() {
        #expect(MapStyle.standard.tileURL == nil)
    }

    @Test("Terrain tile URL contains required placeholders")
    func terrainTileURLHasPlaceholders() {
        let tileURL = MapStyle.terrain.tileURL
        #expect(tileURL?.contains("{z}") == true)
        #expect(tileURL?.contains("{x}") == true)
        #expect(tileURL?.contains("{y}") == true)
    }

    @Test("Terrain tile URL uses HTTPS")
    func terrainTileURLUsesHTTPS() {
        let tileURL = MapStyle.terrain.tileURL
        #expect(tileURL?.hasPrefix("https://") == true)
    }

    @Test("Terrain tile URL points to OpenTopoMap")
    func terrainTileURLPointsToOpenTopoMap() {
        let tileURL = MapStyle.terrain.tileURL
        #expect(tileURL?.contains("opentopomap.org") == true)
    }

    // MARK: - Style URL Tests

    @Test("Standard style has style URL")
    func standardStyleHasStyleURL() {
        #expect(MapStyle.standard.styleURL != nil)
    }

    @Test("Terrain style does not have style URL")
    func terrainStyleDoesNotHaveStyleURL() {
        #expect(MapStyle.terrain.styleURL == nil)
    }

    @Test("Standard style URL scheme is HTTPS")
    func standardStyleURLIsHTTPS() {
        let url = MapStyle.standard.styleURL
        #expect(url?.scheme == "https")
    }

    @Test("Standard style URL host is OpenFreeMap")
    func standardStyleURLHostIsOpenFreeMap() {
        let url = MapStyle.standard.styleURL
        #expect(url?.host?.contains("openfreemap") == true)
    }

    @Test("Standard style URL path contains styles")
    func standardStyleURLPathContainsStyles() {
        let url = MapStyle.standard.styleURL
        #expect(url?.path.contains("styles") == true)
    }

    // MARK: - Display Name Tests

    @Test("All styles have display names")
    func allStylesHaveDisplayNames() {
        for style in MapStyle.allCases {
            #expect(!style.displayName.isEmpty)
        }
    }

    @Test("Display names are user-friendly")
    func displayNamesAreUserFriendly() {
        #expect(MapStyle.standard.displayName == "Standard")
        #expect(MapStyle.terrain.displayName == "Terrain")
    }

    @Test("Display names do not contain underscores")
    func displayNamesDoNotContainUnderscores() {
        for style in MapStyle.allCases {
            #expect(!style.displayName.contains("_"))
        }
    }

    // MARK: - Identifier Tests

    @Test("All styles have unique identifiers")
    func allStylesHaveUniqueIdentifiers() {
        let ids = MapStyle.allCases.map(\.id)
        let uniqueIds = Set(ids)
        #expect(ids.count == uniqueIds.count)
    }

    @Test("Identifiers match raw values")
    func identifiersMatchRawValues() {
        for style in MapStyle.allCases {
            #expect(style.id == style.rawValue)
        }
    }

    // MARK: - Raster Tiles Flag Tests

    @Test("Terrain style uses raster tiles")
    func terrainStyleUsesRasterTiles() {
        #expect(MapStyle.terrain.usesRasterTiles == true)
    }

    @Test("Standard style does not use raster tiles")
    func standardStyleDoesNotUseRasterTiles() {
        #expect(MapStyle.standard.usesRasterTiles == false)
    }

    @Test("Raster tiles flag is consistent with tile URL")
    func rasterTilesFlagConsistentWithTileURL() {
        for style in MapStyle.allCases {
            let hasTileURL = style.tileURL != nil
            #expect(style.usesRasterTiles == hasTileURL)
        }
    }

    // MARK: - Attribution Tests

    @Test("Terrain style has attribution")
    func terrainStyleHasAttribution() {
        #expect(MapStyle.terrain.attribution != nil)
    }

    @Test("Terrain attribution mentions OpenTopoMap")
    func terrainAttributionMentionsOpenTopoMap() {
        #expect(MapStyle.terrain.attribution?.contains("OpenTopoMap") == true)
    }

    @Test("Terrain attribution mentions license")
    func terrainAttributionMentionsLicense() {
        #expect(MapStyle.terrain.attribution?.contains("CC-BY-SA") == true)
    }

    @Test("Attributions are non-empty when present")
    func attributionsAreNonEmptyWhenPresent() {
        for style in MapStyle.allCases {
            if let attribution = style.attribution {
                #expect(!attribution.isEmpty)
            }
        }
    }

    // MARK: - Equatable Tests

    @Test("Same styles are equal")
    func sameStylesAreEqual() {
        #expect(MapStyle.terrain == MapStyle.terrain)
        #expect(MapStyle.standard == MapStyle.standard)
    }

    @Test("Different styles are not equal")
    func differentStylesAreNotEqual() {
        #expect(MapStyle.terrain != MapStyle.standard)
    }

    // MARK: - CaseIterable Tests

    @Test("All cases are enumerable")
    func allCasesAreEnumerable() {
        let allCases = MapStyle.allCases
        #expect(allCases.contains(.standard))
        #expect(allCases.contains(.terrain))
    }

    @Test("All cases count is correct")
    func allCasesCountIsCorrect() {
        #expect(MapStyle.allCases.count == 2)
    }

    // MARK: - Mutual Exclusivity Tests

    @Test("Each style uses exactly one source type")
    func eachStyleUsesExactlyOneSourceType() {
        for style in MapStyle.allCases {
            let hasStyleURL = style.styleURL != nil
            let hasTileURL = style.tileURL != nil
            // Exactly one should be true
            #expect(hasStyleURL != hasTileURL, "Style \(style) should use exactly one source type")
        }
    }
}
