import Foundation

/// Represents a downloadable/downloaded offline map region.
struct OfflineRegion: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let style: MapStyle
    let bounds: CoordinateBounds
    let minZoom: Int
    let maxZoom: Int
    let createdAt: Date
    var downloadProgress: Double
    var sizeBytes: Int64
    var state: DownloadState

    /// Indicates whether trail data has been cached for this region.
    var hasTrailData: Bool

    /// ID of the parent zoom 8 grid cell for grouping purposes.
    /// Used to organize downloaded regions in the UI.
    let parentCellID: String?

    init(
        id: UUID = UUID(),
        name: String,
        style: MapStyle,
        bounds: CoordinateBounds,
        minZoom: Int = 10,
        maxZoom: Int = 17,
        createdAt: Date = Date(),
        downloadProgress: Double = 0,
        sizeBytes: Int64 = 0,
        state: DownloadState = .pending,
        hasTrailData: Bool = false,
        parentCellID: String? = nil
    ) {
        self.id = id
        self.name = name
        self.style = style
        self.bounds = bounds
        self.minZoom = minZoom
        self.maxZoom = maxZoom
        self.createdAt = createdAt
        self.downloadProgress = downloadProgress
        self.sizeBytes = sizeBytes
        self.state = state
        self.hasTrailData = hasTrailData
        self.parentCellID = parentCellID
    }

    /// Human-readable size string.
    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    /// Whether the region has been fully downloaded.
    var isComplete: Bool {
        state == .complete
    }

    /// Whether the region is currently being downloaded.
    var isDownloading: Bool {
        state == .downloading
    }
}

/// The download state of an offline region.
enum DownloadState: String, Codable, Equatable {
    case pending
    case downloading
    case complete
    case failed

    var displayName: String {
        switch self {
        case .pending: "Pending"
        case .downloading: "Downloading"
        case .complete: "Complete"
        case .failed: "Failed"
        }
    }
}
