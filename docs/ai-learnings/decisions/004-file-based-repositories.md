# ADR-004: File-Based Repositories

## Status
Accepted

## Context
The app needs to persist:
- Offline region metadata (bounds, download status, tile counts)
- Trail data fetched from Overpass API
- Fog of War cell exploration state

Options considered:
1. CoreData - Apple's traditional persistence framework
2. SwiftData - Modern Swift-native persistence
3. File-based JSON - Simple file I/O with Codable

## Decision
Use file-based JSON repositories with the Repository pattern:

```swift
protocol OfflineRegionRepository {
    func loadRegions() async throws -> [OfflineRegion]
    func saveRegions(_ regions: [OfflineRegion]) async throws
}

final class FileOfflineRegionRepository: OfflineRegionRepository {
    // Stores JSON in Documents/offline_regions.json
}
```

Data locations:
- Offline regions: `Documents/offline_regions.json`
- Trail data: `Documents/trails/{regionId}/trails.json`
- Fog of War: `Documents/fog_of_war/cells.json`

## Consequences

### Positive
- Simple to debug: can inspect JSON files directly
- No migration complexity (version field in JSON for future changes)
- Fast startup: no database initialization
- Easy to test: mock repositories with in-memory implementations

### Negative
- No query capabilities (must load all data and filter in memory)
- Concurrent write handling is manual (though rare in this app)
- No relationships between entities (but we don't need them)

## Related
- `MapOutClone/Data/Repositories/FileOfflineRegionRepository.swift`
- `MapOutClone/Data/Repositories/FileTrailRepository.swift`
- `MapOutClone/Domain/Protocols/OfflineRegionRepository.swift`
