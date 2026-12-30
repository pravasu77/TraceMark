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
- [x] Window screenshot, app name, Finder window title, capture date and time (verified on target Mac)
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

**v0.2 source prototype (Mac validation pending).** The v0.1 app was built, launched and verified with a real Finder capture on the target M2 Mac. This update adds a native visual library, search, collections, notes, tags, favourites, archive and source-app reopening. The gallery must be compiled and tested on the target Mac. Browser-specific URLs, OCR, dedicated voice input, SQLite migration and performance measurements remain planned.

## Build and run

Requires macOS 14 or newer and compatible Swift Command Line Tools (or Xcode). No third-party dependency manager or paid developer membership is needed for a personal local build.

From the repository root:

```bash
bash scripts/build.sh --run
```

Quit any existing TraceMark instance before rebuilding. The script creates a fresh, locally signed app bundle under `build/` and launches it when given `--run`, preventing updates from overwriting a protected previous bundle.

Look for the bookmark icon in the menu bar. Choose **Capture Active Window**, or press **Option + Shift + M** while viewing another app. Grant Screen Recording permission if requested; quit and reopen the newly built copy if necessary. Captures remain in `~/Library/Application Support/TraceMark/Captures` between builds.

Choose **Open Library** to browse saved screenshots. Click a card to edit its title, note, tags and collection, favourite or archive it, or open the source app. macOS Dictation can be used in the note field. The gallery uses on-demand downsampled thumbnails and releases its window content when closed.

See the [v0.1 validation guide](docs/V0.1_TEST_GUIDE.md) and [v0.2 validation guide](docs/V0.2_TEST_GUIDE.md). Exact source links, OCR and dedicated voice capture are not implemented yet.

## Documentation

- [Product specification](docs/PRODUCT_SPEC.md)
- [Technical architecture](docs/ARCHITECTURE.md)
- [Roadmap and test plan](docs/ROADMAP_AND_TESTS.md)
- [Development journal](docs/DEVLOG.md)
- [v0.2 development journal](docs/V0.2_DEVLOG.md)
- [Portfolio case-study outline](docs/PORTFOLIO.md)

## Privacy and storage

Captures are explicitly initiated by the user. The intended design is local-first, with no continuous screen recording, telemetry, external AI service, or automatic uploads. Capture data, screenshots, OCR text and recordings must never be committed to Git.

Exact reopening depends on whether the originating application exposes a URL, document path, or supported deep link. The screenshot, app name, and a fallback search hint remain useful even where exact reopening is unavailable.
