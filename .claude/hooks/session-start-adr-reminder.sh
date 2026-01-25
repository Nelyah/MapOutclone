#!/bin/bash
# Session start hook that reminds Claude to check ADRs for architectural changes.
# This outputs context that gets injected into Claude's session.

cat << 'EOF'
## Reminder: Check AI-Learnings Before Architectural Changes

When working on tasks involving offline behavior, map layers, overlays,
style building, or OfflineManager, consult the relevant ADRs in
`docs/ai-learnings/decisions/` first. These document past decisions and
prevent repeating mistakes.

Quick reference:
- 001: Offline-first architecture
- 002: PostLoadModifier pattern
- 003: StyleOverlay pattern
- 004: File-based repositories
- 005: No local file:// URLs for glyphs
- 006: OfflineManager state mutations
- 007: Thunderforest vector PBF extension
EOF
