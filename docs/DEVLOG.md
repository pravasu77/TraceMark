# Development journal

## 2026-12-30 — Discovery and initial technical direction

- Initial idea: Safari bookmark extension with dictation and a visual library.
- Expanded scope: native macOS companion that can capture information from Safari, Edge, local files, music and other apps.
- Core capture: screenshot, timestamp, originating app, original link or path when available, dictation, tags and visual search.
- Core constraint: lightweight on an 8 GB MacBook Air M2; screenshot storage is acceptable, but avoid a heavy always-on process. Use explicit captures, native UI, thumbnails and on-demand processing.
- Source reopening is capability-dependent. Browser links can be saved when accessible; arbitrary in-app state cannot be promised. Echo Music needs an adapter investigation and fallback.
- Personal installation should not require an Apple Developer subscription. Prefer checking the existing Command Line Tools first; package a tested .app and optional .dmg.
- Project documentation created before implementation, to preserve design rationale and portfolio evidence.
- **Next:** identify the installed macOS SDK/toolchain; implement the smallest native capture and reopening prototype; record actual tests.

## Entry template

### YYYY-MM-DD — Milestone or decision

- Goal:
- Changes (include paths/commit if available):
- Tradeoff or design decision:
- Verification (commands, environment, observed result):
- Unresolved issue or limitation:
- Next action:
