# TraceMark

> Capture what matters. Find where you left off.

TraceMark is a **planned native macOS app** for capturing useful moments across apps, organizing them into a visual personal library, and returning to their original sources. It combines the convenience of rapid voice capture with the organization of a visual bookmark manager.

## Why TraceMark?

Traditional bookmarks save URLs, not the context in which something caught your attention. Screenshots preserve context but often lose the original link. TraceMark aims to connect the two: a screenshot, timestamp, relevant app, original resource when available, and a personal note in one searchable record.

## Planned experience

1. Invoke TraceMark from a global shortcut or its menu-bar icon.
2. Capture the frontmost window and identify its source application.
3. Dictate or type an optional note, collection, and tags.
4. Save the capture to a local library.
5. Search or browse visual cards, then choose **Open original** to return to the source when supported.

## Target features

- [ ] Lightweight native menu-bar app and global capture shortcut
- [ ] Window screenshot with application name, window title, capture date and time
- [ ] Safari and Microsoft Edge URL capture and reopening
- [ ] Notes, collections, tags, favourites and search
- [ ] Local on-device OCR for searching screenshot text
- [ ] Dictation and an optional push-to-talk workflow
- [ ] Lazy thumbnail loading, compact image storage and export/import
- [ ] Source-aware reopening for files and supported app links

## Planned stack

| Component | Technology |
| --- | --- |
| UI and menu bar | SwiftUI + AppKit |
| Screen capture | ScreenCaptureKit |
| App identity/reopening | NSWorkspace |
| Browser source extraction | Safari / Edge adapters, with user-granted permissions |
| OCR | Apple Vision |
| Voice entry | macOS Dictation initially; optional Speech framework integration |
| Persistence | SQLite and local image files |
| Build/distribution | Swift + macOS SDK; local .app bundle and optional .dmg |

## Development status

**v0.1 source prototype (Mac validation pending).** The initial menu-bar capture implementation and command-line build script are included. Native compilation, capture verification and performance measurements must be completed on a Mac before claiming v0.1 works.

## Build the first prototype

Requires macOS 14 or newer and compatible Swift Command Line Tools (or Xcode). No third-party dependency manager or paid developer membership is needed for a personal local build.

From the repository root:

```bash
bash scripts/build.sh
open build/TraceMark.app
```

Look for the bookmark icon in the menu bar. Choose **Capture Active Window**, or press **Option + Shift + M** while viewing another app. Grant Screen Recording permission if requested; quit and reopen TraceMark if necessary. The prototype saves JPEG screenshots and JSON metadata in `~/Library/Application Support/TraceMark/Captures`. Use **Open Captures Folder** in the menu.

See the [v0.1 validation guide](docs/V0.1_TEST_GUIDE.md). Browser URLs, visual library, voice input and OCR are planned next, not part of this prototype.

## Documentation

- [Product specification](docs/PRODUCT_SPEC.md)
- [Technical architecture](docs/ARCHITECTURE.md)
- [Roadmap and test plan](docs/ROADMAP_AND_TESTS.md)
- [Development journal](docs/DEVLOG.md)
- [Portfolio case-study outline](docs/PORTFOLIO.md)

## Privacy and storage

Captures are explicitly initiated by the user. The intended design is local-first, with no continuous screen recording, telemetry, external AI service, or automatic uploads. Capture data, screenshots, OCR text and recordings must never be committed to Git.

Exact reopening depends on whether the originating application exposes a URL, document path, or supported deep link. The screenshot, app name, and a fallback search hint remain useful even where exact reopening is unavailable.
