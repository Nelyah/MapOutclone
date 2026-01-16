import Foundation
import MapLibre

extension OfflineManager {
    /// Resolves a style URL for the given map style.
    func getStyleURL(for style: MapStyle) throws -> URL {
        try styleProviderFactory(style).currentStyleURL()
    }

    /// Starts observing progress updates for a primary pack.
    func observePackProgress(_ pack: MLNOfflinePack, for regionID: UUID) {
        let observer = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.MLNOfflinePackProgressChanged,
            object: pack,
            queue: .main
        ) { [weak self] notification in
            guard let pack = notification.object as? MLNOfflinePack else { return }
            self?.handlePackProgress(pack, for: regionID)
        }
        packObservers[regionID] = observer
    }

    /// Starts observing progress updates for a contour pack.
    func observeContourPackProgress(_ pack: MLNOfflinePack, for regionID: UUID) {
        let observer = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.MLNOfflinePackProgressChanged,
            object: pack,
            queue: .main
        ) { [weak self] notification in
            guard let pack = notification.object as? MLNOfflinePack else { return }
            self?.handleContourPackProgress(pack, for: regionID)
        }
        contourObservers[regionID] = observer
    }

    /// Handles progress updates for contour packs.
    func handleContourPackProgress(_ pack: MLNOfflinePack, for regionID: UUID) {
        let isComplete = pack.state == .complete
        if isComplete {
            contourPacks.removeValue(forKey: regionID)
            if let observer = contourObservers.removeValue(forKey: regionID) {
                NotificationCenter.default.removeObserver(observer)
            }
            let progress = pack.progress
            let contourCompletionMessage = "Contour pack complete for region \(regionID) " +
                "(resources=\(progress.countOfResourcesCompleted)/\(progress.countOfResourcesExpected), " +
                "bytes=\(progress.countOfBytesCompleted))"
            AppLogger.offline.info(contourCompletionMessage)
            checkRegionCompletion(for: regionID)
        }
    }

    /// Checks if both main and contour packs are complete and finalizes region state.
    func checkRegionCompletion(for regionID: UUID) {
        let mainPackDone = activePacks[regionID] == nil
        let contourPackDone = contourPacks[regionID] == nil

        if mainPackDone, contourPackDone {
            guard var region = regions.first(where: { $0.id == regionID }) else { return }
            if region.state != .complete {
                region.state = .complete
                region.downloadProgress = 1.0
                updateRegion(region)
                saveRegionsToStorage()
            }
        }
    }

    /// Handles progress updates for main packs.
    func handlePackProgress(_ pack: MLNOfflinePack, for regionID: UUID) {
        guard var region = regions.first(where: { $0.id == regionID }) else { return }

        let progress = pack.progress
        let completed = Double(progress.countOfResourcesCompleted)
        let expected = Double(progress.countOfResourcesExpected)

        if expected > 0 {
            region.downloadProgress = min(completed / expected, 0.99)
        }

        region.sizeBytes = Int64(progress.countOfBytesCompleted)

        if pack.state == .complete {
            activePacks.removeValue(forKey: regionID)
            if let observer = packObservers.removeValue(forKey: regionID) {
                NotificationCenter.default.removeObserver(observer)
            }
            checkRegionCompletion(for: regionID)
        }

        updateRegion(region)
    }
}
