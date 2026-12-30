# Architecture and design decisions

**Status:** Proposed, to be validated against the installed macOS SDK and real apps.

## Component diagram

```mermaid
flowchart TD
    H[Hotkey or menu bar] --> C[Capture coordinator]
    C --> A[Frontmost app and source adapters]
    C --> S[ScreenCaptureKit]
    A --> P[Review and metadata panel]
    S --> P
    P --> D[Local repository]
    S --> O[On-device Vision OCR]
    O --> D
    D --> I[(SQLite metadata)]
    D --> F[(Local images and thumbnails)]
    I --> L[Visual library and search]
    F --> L
    L --> R[Source reopening service]
    R --> B[Browser / document / app / supported URL]
```

## Modules

- **CaptureCoordinator:** snapshots the target app immediately; requests capture and adapter metadata; coordinates review, persistence and error handling.
- **AppContextProvider:** reads bundle ID, display name and relevant window title on demand. Use only permitted API access, not hidden app data.
- **SourceAdapter:** browser-specific URL extraction (Safari and Edge first), file context when available, documented deep links for compatible apps. Apple Events/Accessibility access is opt-in and only used where required.
- **VoiceInput:** start with macOS Dictation in editable fields; investigate an explicitly activated Speech-based microphone button later. A small deterministic command grammar could parse collections and tags.
- **CaptureStore:** persists structured metadata and image paths, handles deletion/export/import; writes entries transactionally.
- **OCRIndexer:** runs on demand, asynchronously using Vision; index results for local search. Do not upload screenshots or transcripts.
- **LibraryView:** virtualized thumbnail grid/list, collection navigation, filters and detail view.
- **SourceOpener:** validates saved URL or path and prefers the recorded application where available. Falls back to launching the app or displaying the context. Never invent unsupported deep links.

## Example record (design, not implemented)

```json
{
  "id": "uuid",
  "capturedAt": "2026-12-30T15:40:00+05:30",
  "title": "Operating systems revision",
  "source": {
    "appName": "Safari",
    "bundleId": "com.apple.Safari",
    "windowTitle": "Operating systems revision",
    "kind": "web",
    "url": "https://example.com/notes",
    "filePath": null,
    "deepLink": null
  },
  "imagePath": "captures/uuid.jpg",
  "thumbnailPath": "thumbnails/uuid.jpg",
  "note": "Revise before the next mock test.",
  "collection": "GATE",
  "tags": ["operating-systems", "revision"],
  "ocrText": "",
  "starred": false,
  "archived": false
}
```

Store timestamps in an unambiguous format; render in the user's local time zone. Store paths relative to the application-data directory where appropriate. Use unique IDs and internal references rather than making a user's captured URL unique, since several captures of one webpage may be useful. Provide duplicate hints rather than silently discarding distinct moments.

## Design decisions

| ID | Decision | Rationale / verification |
| --- | --- | --- |
| ADR-001 | Native SwiftUI/AppKit over Electron | Avoid bundling a browser runtime; measure idle and active memory on M2. |
| ADR-002 | User-triggered capture only | Reduce RAM/CPU, protect private screen content and avoid always-on logging. |
| ADR-003 | SQLite metadata + image files | Efficient search, export and deletion; batch thumbnail loads and test consistency. |
| ADR-004 | Explicit source adapters + fallback | No universal API restores every app's exact state; verify each supported adapter. |
| ADR-005 | Dictation before AI | Voice entry without external API costs; test on-device availability via system settings. |
| ADR-006 | Local build before distribution | Command Line Tools may be sufficient; validate the macOS SDK, package the .app and optional DMG only after a tested build. |

## Build and permission notes

- A native app can be built and tested for personal use without paid Apple Developer Program membership. Full Xcode is optional for a CLI-driven build when the required SDK and toolchain are available.
- A locally signed .app is the deliverable; a .dmg is an optional distribution container, not a signing or notarization mechanism.
- Screen Recording is necessary for window captures. Microphone/Speech permissions are only needed if implementing the dedicated speech flow. Automation or Accessibility permissions may be required for specific integrations; do not demand unnecessary broad access.
- Never disable Gatekeeper globally; public notarized distribution can be considered separately.

## References

- [Apple ScreenCaptureKit](https://developer.apple.com/documentation/ScreenCaptureKit)
- [Apple NSWorkspace](https://developer.apple.com/documentation/appkit/nsworkspace)
- [Apple Vision text recognition](https://developer.apple.com/documentation/vision/recognizing-text-in-images)
- [Apple Speech](https://developer.apple.com/documentation/Speech)
- [Apple URL scheme documentation](https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app)
- [Apple Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools)
- [Apple Developer membership overview](https://developer.apple.com/help/account/membership/programs-overview/)
