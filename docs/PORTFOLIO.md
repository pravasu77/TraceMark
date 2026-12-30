# Portfolio case-study outline

## Working title

TraceMark — a local-first visual memory vault for macOS

## Planned problem/solution statement

TraceMark is being designed to bridge the gap between bookmarks and screenshots. A single capture records the visual context, source application, date, and original link or path where possible. The goal is to make useful moments searchable and easy to revisit, with voice annotation and a lightweight native Mac experience.

## What to demonstrate after implementation

1. A short capture-to-reopen demo from Safari and Edge.
2. Capture from another desktop app, with an honest fallback if no deep link exists.
3. Search by tags and recognized screenshot text.
4. Design rationale: native UI, on-demand capture, local-first storage, privacy.
5. Actual measured memory/use of disk and response times on the target M2.
6. Architecture diagram and a clear description of technical limitations.

## Evidence to collect

- Redacted screenshots or a demo using synthetic/example content (never personal captures).
- Verified benchmarks and test matrix.
- Meaningful Git commits and a release tag.
- Final README with reproducible build and installation instructions.
- A short reflection on design decisions, challenges and future improvements.

## Draft project card (planning stage)

**TraceMark** | Native macOS productivity app (in development)  
A visual capture and bookmarking experience designed to preserve screenshots, source context, and voice notes in a searchable local library. Planned stack: SwiftUI, AppKit, ScreenCaptureKit, Vision and SQLite.

**After release:** replace planned/in-development wording only with features and metrics actually verified. Do not present a prototype as a finished release.
