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

## 2026-12-30 — Native capture source prototype

- Confirmed the target Mac already has Command Line Tools, Swift 6.4.4 and macOS 27.3 SDK (arm64). Full Xcode is not required for the proposed build.
- Added a native AppKit menu-bar process (no continuous monitor), a Carbon hotkey, ScreenCaptureKit single-window capture, JPEG compression and per-capture JSON metadata.
- Source app and window selection are explicit; no fallback to capturing the entire display if no appropriate window exists.
- Used private local capture folders and staged writes; no external requests and no audio capture. SQLite and the visual library will replace/expand the prototype persistence later.
- Added the command-line build script, bundle manifest and intentional local ad-hoc signing.
- Verification still pending: compile and sign on the target Mac, grant permissions, verify real captures in Safari and Edge, and measure memory. Do not label this release as validated until these checks pass.

### v0.1 Mac validation
- Native build and menu-bar launch confirmed on M2.
- Finder window screenshot and JSON metadata verified.
- Capture dimensions: 1800 × 907.
- Safari/Edge capture and idle RAM measurements pending.

### v0.2 Mac validation
- Native app built and launched after the CLT compatibility fix.
- Gallery interactions and memory benchmarking remain to be fully verified.
