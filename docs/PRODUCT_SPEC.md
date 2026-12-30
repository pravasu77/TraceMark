# Product specification

**Working name:** TraceMark  
**Target:** Apple Silicon macOS (initial testing on a MacBook Air M2, 8 GB RAM)  
**Status:** Proposed MVP; implementation and validation pending.

## Problem

Useful information is scattered across browser tabs, local files, music apps, and other desktop applications. A screenshot alone does not preserve a route back to its source, and a bookmark alone does not preserve the visual context. Capturing context should be quick, without repeatedly typing titles and notes.

## User stories

- While browsing Safari or Edge, I can capture the active page with its screenshot, URL, and timestamp.
- In another app, I can capture a window and know which application it came from.
- I can dictate a note and tags, rather than type them every time.
- I can browse my captures visually, search by text (including text in screenshots), and filter by app, collection, date, or tags.
- I can reopen the original webpage or local document in a suitable app, or launch the originating app if its exact internal screen cannot be restored.
- I can save a song discovery from Echo Music; if there is a verified share/track URL, I can reopen it. Otherwise the screenshot and identifiable song information provide a search hint.

## Capture flow

1. Trigger by a configurable keyboard shortcut or menu-bar button. No always-listening microphone in the MVP.
2. Identify the frontmost app/window **before** showing TraceMark's own capture UI.
3. Capture the permitted window (or a user-selected capture region/screen) and extract source metadata.
4. Display a small preview with optional title, note, collection and tags. Focus the note field for macOS Dictation.
5. Save or cancel. Cancellation must not leave orphaned screenshots.
6. Index text locally; show the new card in the library.

## Library UI

- Compact menu-bar capture panel; full library window with collection sidebar.
- Grid and list views with thumbnails, app icon/name, date and title.
- Search across URLs, OCR, notes, title, app name and tags.
- Filter by collection, app, date or favourites; edit and archive entries.
- Detail view: screenshot, original metadata, spoken note, tags, **Open original**, and **Copy link** when available.
- Native light and dark appearances; keyboard navigation and accessible controls.

## What returning to a source means

| Source | First-choice reopening | Fallback |
| --- | --- | --- |
| Safari / Edge | Saved URL in original available browser | Open URL in default browser |
| Finder / Preview / supported editors | Verified document or file path | Reveal file/folder or launch source app |
| Echo Music and other media apps | Documented, tested track/share URL | Launch app and show song/artist as a search hint |
| Other apps | Supported deep link if captured | Reopen app, preserve screenshot and title |

An application name is not proof of a deep link. Do not claim to restore arbitrary scroll positions, private app state, or media playback time. Some apps or protected windows may block screenshots.

## Non-functional requirements

- Native UI; no Electron, embedded web app, or bundled AI model.
- No always-on capture or audio recording. Ask for permissions only when necessary, and gracefully support denial/cancellation.
- Local-first data. No network/account requirement for core features; macOS Dictation availability may depend on user settings and supported language.
- Idle RAM **target** below 100 MB on the target 8 GB Mac, subject to measurement and iteration. Report actual memory footprint; no unverified performance claims.
- Store compressed screenshot files with lightweight thumbnails. Support a storage overview, deletion and export; preserve originals until the user chooses otherwise.
- No paid Apple Developer Program or paid API key required for the personal-use build. Use a locally built, appropriately signed app; public notarized distribution is a separate decision.
