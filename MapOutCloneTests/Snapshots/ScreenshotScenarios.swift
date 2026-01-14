import CoreLocation
import Foundation
@testable import MapOutClone

/// Defines a screenshot scenario with all necessary state configuration.
struct ScreenshotScenario: Identifiable {
    let id: String
    let description: String
    let viewType: ViewType
    let mapCenter: CLLocationCoordinate2D
    let mapZoom: Double
    let mapStyle: MapStyle
    let offlineRegions: [OfflineRegion]
    let deviceConfig: DeviceConfig

    /// The type of view to screenshot.
    enum ViewType: String, Codable {
        case contentView
        case gridDownloadView
        case offlineRegionsList
    }

    /// Device configuration for screenshot dimensions.
    enum DeviceConfig: String, Codable {
        case iPhone15Pro
        case iPhone15ProMax
        case iPadPro129

        var size: CGSize {
            switch self {
            case .iPhone15Pro:
                CGSize(width: 393, height: 852)
            case .iPhone15ProMax:
                CGSize(width: 430, height: 932)
            case .iPadPro129:
                CGSize(width: 1024, height: 1366)
            }
        }

        var displayName: String {
            switch self {
            case .iPhone15Pro:
                "iPhone 15 Pro"
            case .iPhone15ProMax:
                "iPhone 15 Pro Max"
            case .iPadPro129:
                "iPad Pro 12.9"
            }
        }
    }
}

/// Factory methods for creating screenshot scenarios.
enum ScreenshotScenarios {
    /// Default Switzerland view at zoom 8.
    static func defaultMap() -> ScreenshotScenario {
        ScreenshotScenario(
            id: "default_map",
            description: "Default map view showing Switzerland",
            viewType: .contentView,
            mapCenter: MapDefaults.defaultCenter,
            mapZoom: MapDefaults.initialZoom,
            mapStyle: .standard,
            offlineRegions: [],
            deviceConfig: .iPhone15Pro
        )
    }

    /// Paris at zoom 12 with download grid visible.
    static func parisDownloadMode() -> ScreenshotScenario {
        ScreenshotScenario(
            id: "paris_download_mode",
            description: "Grid download view centered on Paris",
            viewType: .gridDownloadView,
            mapCenter: CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522),
            mapZoom: 12.0,
            mapStyle: .terrain,
            offlineRegions: [],
            deviceConfig: .iPhone15Pro
        )
    }

    /// Empty offline regions list.
    static func regionsListEmpty() -> ScreenshotScenario {
        ScreenshotScenario(
            id: "regions_list_empty",
            description: "Offline regions list when empty",
            viewType: .offlineRegionsList,
            mapCenter: MapDefaults.defaultCenter,
            mapZoom: 8.0,
            mapStyle: .standard,
            offlineRegions: [],
            deviceConfig: .iPhone15Pro
        )
    }

    /// Offline regions list with multiple downloads.
    static func regionsListPopulated() -> ScreenshotScenario {
        ScreenshotScenario(
            id: "regions_list_populated",
            description: "Offline regions list with multiple downloaded areas",
            viewType: .offlineRegionsList,
            mapCenter: MapDefaults.defaultCenter,
            mapZoom: 8.0,
            mapStyle: .standard,
            offlineRegions: mockDownloadedRegions(),
            deviceConfig: .iPhone15Pro
        )
    }

    /// Map view with an active download in progress.
    static func downloadInProgress() -> ScreenshotScenario {
        ScreenshotScenario(
            id: "download_in_progress",
            description: "Map view with partial download progress",
            viewType: .contentView,
            mapCenter: CLLocationCoordinate2D(latitude: 46.5, longitude: 8.0),
            mapZoom: 12.0,
            mapStyle: .standard,
            offlineRegions: mockDownloadingRegions(),
            deviceConfig: .iPhone15Pro
        )
    }

    /// Map view showing grayscale overlay with completed download cutout.
    /// This scenario verifies that completed downloads create transparent holes
    /// in the gray overlay, allowing the map to show through.
    static func grayscaleWithCutout() -> ScreenshotScenario {
        ScreenshotScenario(
            id: "grayscale_with_cutout",
            description: "Grayscale overlay with cutout for downloaded region",
            viewType: .contentView,
            mapCenter: CLLocationCoordinate2D(latitude: 46.5, longitude: 8.0),
            mapZoom: 12.0,
            mapStyle: .standard,
            offlineRegions: mockCompletedRegions(),
            deviceConfig: .iPhone15Pro
        )
    }

    /// Creates mock regions that are fully downloaded.
    private static func mockCompletedRegions() -> [OfflineRegion] {
        let fixedDate = Date(timeIntervalSince1970: 1_735_725_600)

        return [
            OfflineRegion(
                name: "Alps Region",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CLLocationCoordinate2D(latitude: 46.0, longitude: 7.5),
                    northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.5)
                ),
                minZoom: 10,
                maxZoom: 17,
                createdAt: fixedDate,
                downloadProgress: 1.0,
                sizeBytes: 45_000_000,
                state: .complete
            ),
        ]
    }

    /// Creates mock regions with an active download.
    private static func mockDownloadingRegions() -> [OfflineRegion] {
        let fixedDate = Date(timeIntervalSince1970: 1_735_725_600)

        return [
            OfflineRegion(
                name: "Alps Region",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CLLocationCoordinate2D(latitude: 46.0, longitude: 7.5),
                    northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.5)
                ),
                minZoom: 10,
                maxZoom: 17,
                createdAt: fixedDate,
                downloadProgress: 0.65,
                sizeBytes: 45_000_000,
                state: .downloading
            ),
        ]
    }

    /// Creates mock downloaded regions for screenshot scenarios.
    /// Uses fixed dates for deterministic snapshot rendering.
    private static func mockDownloadedRegions() -> [OfflineRegion] {
        // Fixed date for deterministic snapshot tests (Jan 1, 2025 10:00 UTC)
        let fixedDate = Date(timeIntervalSince1970: 1_735_725_600)

        return [
            OfflineRegion(
                name: "Alps Region",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CLLocationCoordinate2D(latitude: 46.0, longitude: 7.5),
                    northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.5)
                ),
                minZoom: 10,
                maxZoom: 17,
                createdAt: fixedDate,
                downloadProgress: 1.0,
                sizeBytes: 45_000_000,
                state: .complete
            ),
            OfflineRegion(
                name: "Zurich City",
                style: .terrain,
                bounds: CoordinateBounds(
                    southwest: CLLocationCoordinate2D(latitude: 47.3, longitude: 8.4),
                    northeast: CLLocationCoordinate2D(latitude: 47.5, longitude: 8.6)
                ),
                minZoom: 10,
                maxZoom: 17,
                createdAt: fixedDate,
                downloadProgress: 1.0,
                sizeBytes: 12_500_000,
                state: .complete
            ),
        ]
    }
}

// MARK: - JSON Configuration for CLI

/// JSON-decodable configuration for custom scenarios via CLI.
struct ScenarioConfig: Codable {
    let id: String
    let viewType: String
    let latitude: Double
    let longitude: Double
    let zoom: Double
    let style: String
    let device: String

    /// Converts JSON config to a ScreenshotScenario.
    func toScenario() -> ScreenshotScenario {
        ScreenshotScenario(
            id: id,
            description: "Custom scenario from CLI",
            viewType: parseViewType(viewType),
            mapCenter: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            mapZoom: zoom,
            mapStyle: parseStyle(style),
            offlineRegions: [],
            deviceConfig: parseDevice(device)
        )
    }

    private func parseViewType(_ type: String) -> ScreenshotScenario.ViewType {
        switch type {
        case "gridDownload":
            .gridDownloadView
        case "regionsList":
            .offlineRegionsList
        default:
            .contentView
        }
    }

    private func parseStyle(_ style: String) -> MapStyle {
        switch style {
        case "terrain":
            .terrain
        default:
            .standard
        }
    }

    private func parseDevice(_ device: String) -> ScreenshotScenario.DeviceConfig {
        switch device {
        case "iPhoneProMax":
            .iPhone15ProMax
        case "iPadPro":
            .iPadPro129
        default:
            .iPhone15Pro
        }
    }
}
