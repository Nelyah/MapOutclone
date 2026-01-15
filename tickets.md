# Architecture & Module Tech Debt Tickets

All tickets completed! 🎉

## Completed Tickets

- **ARCH-001 - ARCH-005**: Clean architecture foundations (completed in previous session)
- **MOD-006**: Split OfflineManager - persistence extracted via OfflineRegionRepository
- **MOD-007**: MapLibre adapters - pure logic in GrayscaleOverlayService, MapLibre code in GridOverlayCalculator
- **MOD-008**: Deduplicated cutout logic - GridOverlayCalculator delegates to GrayscaleOverlayService
- **MOD-009**: Business logic in views - size estimation already delegated to services
- **MOD-010**: Network blocking - introduced NetworkBlockingPolicy protocol with DI
- **MOD-011**: Protocol usage in views - closed (concrete types needed for @Observable)
- **MOD-012**: Architectural boundary tests - ArchitecturalBoundaryTests.swift verifies Domain layer purity
