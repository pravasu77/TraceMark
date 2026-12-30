# Roadmap and validation

| Milestone | Deliverable | Exit criteria |
| --- | --- | --- |
| v0.1 Capture | Native menu-bar executable, shortcut, screenshot, app metadata | Capture from multiple apps without capturing TraceMark itself; cancel safely |
| v0.2 Library | SQLite, local screenshot store, cards, notes, collections and tags | Save, relaunch, search, edit, archive and delete consistently |
| v0.3 Source links | Safari/Edge, file and generic app reopening | Browser URLs and verified file links reopen; unavailable links fall back gracefully |
| v0.4 Voice and OCR | Dictation workflow and local text recognition | Capture and annotate without typing; OCR content is searchable after indexing |
| v0.5 Polish | Native visual design, performance, export/import | Measure idle RAM and capture latency; test many records; restore from backup |
| v1.0 Personal release | Signed local .app and optional .dmg, README with build/run instructions | Tested on target Apple Silicon Mac, documented limitations and install steps |

Echo Music integration is a separate investigation: verify the exact installed app/version and whether the app provides share links or documented deep links. It is not a blocker for a useful first release.

## Manual acceptance test matrix

| ID | Test | Expected outcome |
| --- | --- | --- |
| T01 | Capture active Safari webpage | Screenshot, valid page URL, browser name, timestamp, correct title |
| T02 | Capture active Edge webpage | Same fields; source opens in Edge where available |
| T03 | Capture Preview or local document | Screenshot and app context; original file path when available |
| T04 | Capture from an unsupported app | Screenshot and source app saved; no fabricated URL |
| T05 | Capture a music discovery | Capture metadata; open exact track only if verified link exists |
| T06 | Deny Screen Recording or Automation permission | Clear explanation, recoverable path, no blank record silently saved |
| T07 | Cancel capture | No committed item or orphaned asset |
| T08 | Relaunch application | Records, thumbnails and editable metadata persist |
| T09 | Dictate note using system Dictation | Editable recognized text, no unnecessary background mic |
| T10 | Search OCR text | Matching card found; failed OCR does not prevent capture |
| T11 | Capture same URL twice | Duplicate hint when appropriate; no accidental loss of context |
| T12 | Archive, delete, export/import | Correct record and file handling, import restores intended records |
| T13 | Move/delete source file or remove app | Clear fallback, no crash |
| T14 | Private/protected capture or sensitive screen | User-controlled capture and clear failure if unavailable; no external upload |
| T15 | Run with 100+ sample captures | Smooth thumbnail browsing; measure RAM and disk usage |
| T16 | Fresh installation on Mac | App opens, permission prompts explain purpose and work after approval |

## Performance benchmark log (fill in after implementation)

Use Activity Monitor and local timings on the target machine, with macOS version and sample count recorded. No fabricated measurements.

| Metric | Goal | Observed | Measurement setup |
| --- | --- | --- | --- |
| Idle RAM footprint | Aim for <100 MB | Pending | Menu bar open, capture window closed |
| Capture-to-preview latency | Aim for <2 seconds | Pending | Representative browser capture |
| OCR/index completion | Measure on target Mac | Pending | Same sample screenshot |
| Library scrolling | Responsive | Pending | 100+ records; thumbnail size documented |
| Storage per capture | Track median and range | Pending | Representative screenshot formats |
| CPU at idle | Near zero steady work | Pending | No captures or active indexing |

Benchmark targets are not guarantees; adjust based on measured constraints.
