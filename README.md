# Shift Calendar — roster PDF → monthly shift calendar

Flutter (Material 3) app that reads monthly employee work-schedule PDFs **on the
device**, stores the parsed roster locally, and shows one employee's shift
calendar month by month — or puts two employees **side by side** for comparison.

## What it does

1. **Import** — pick a roster PDF with `file_picker` (a copy is kept in app
   documents).
2. **Parse on device** — `pdfrx` (PDFium) extracts positioned glyphs, and a
   layout-driven parser rebuilds the roster table. Nothing is uploaded.
3. **Persist** — the parsed roster is stored as JSON in a `hive_ce` box, so the
   schedule survives restarts until a new PDF is imported.
4. **Search** — a searchable employee sheet filters staff live by **name**,
   **employee no.** (`No.` column) or **payroll no.**
5. **View** — calendar grid or list of every day of the month, colour coded.
6. **Compare** — pick a second employee and see both schedules day by day, with
   identical shifts, shared days off and differences called out.

### Colour rules

| Colour | Meaning |
| --- | --- |
| `#FFFFFF` | Normal work shift |
| `#BBDEFB` | Day off (`Day Off` in the roster) |
| `#E1BEE7` | Stand-by / night shift (starts >= 22:00 and runs through 07:00) |
| `#ECEFF1` | Training (`TRN`) / anything unrecognised — *not specified by the brief* |

Every colour is paired with a text label and a legend, so nothing relies on
colour alone.

## Compare two employees

The compare button (app bar or the *Compare with another employee* link) adds a
second employee picker next to the normal one. The second picker hides the
employee already shown as **A**, so the same person can never appear twice.

Each day of the roster month is rendered as one row:

| Day | A | | B |
| --- | --- | --- | --- |
| 1 Tue | `07:30` `16:00` | ✕ | `Day off` |
| 2 Wed | `Day off` | ✓ | `Day off` |
| 3 Thu | `22:00` `07:00` | ✓ | `22:00` `07:00` |

- **✓ identical** = both off, or the same category **and** the same start/end
  (`22:00-07:00` vs `22:00-06:30` counts as different).
- **✕ different** = different hours, a different category, or only one of the
  two scheduled that day.
- Filter chips switch between **All / Matches / Differences**; a missing cell
  for both employees is ignored rather than reported as a difference.
- The summary card shows identical days, shared days off, differing days, how
  many days only A or only B works, plus the scheduled-hours difference. Swap
  (⇄) flips A and B.
- Tapping a row opens a detail sheet with both shifts (code, time, duration,
  category).

The second selection is persisted with the roster (`comparePayrollNo` in the
Hive box; `shiftCalendar.comparePayrollNo.v1` in the web build) and revalidated
when a new PDF is imported.

## The PDF layout the parser expects

Extracted from `12. Roster WBA for Dec 2026_Send - signed.pdf` (A4 landscape,
44 employees, 3 pages — pages 1–2 roster, page 3 an Acrobat Sign certificate
that is skipped):

- Header `FOR: DECEMBER 2026` supplies the month/year.
- Columns: `No.` (1..44), `NAME`, `Payroll No.` (5 digits), then 31 day columns
  on a fixed 19.32 pt pitch, then `Total Hour Curr`/`YTD`.
- A `1 2 3 ... 31` strip defines the day-column geometry.
- Cells only ever contain `HH:MM-HH:MM`, `Day Off` or `TRN` (no blank cells).
- **Narrow cells wrap over two lines** (`16:00-` / `00:00`) and `Day Off` splits
  into two words — so cells are rebuilt per column and re-joined.

Parsing strategy (validated against the real file):

1. Group glyphs into words, then rows by vertical proximity.
2. Find the day-header row (ascending run of integers starting at 1) and derive
   column centres/pitch.
3. Take the far-left `No.` of each row as the row anchor; estimate row pitch.
4. Assign each day-column's words to rows by **clustering the column vertically**
   (keeps wrapped second lines together).
5. `No.` = leftmost number, `Payroll No.` = rightmost number left of the grid,
   `NAME` = remaining words.
6. Re-join each cell, then normalise `16:00- 00:00` to `16:00-00:00`.

## Project layout

```
lib/
├── main.dart                     # pdfrx + Hive init, controller wiring
├── app.dart                      # MaterialApp
├── models/                       # Roster, Employee, DayShift, ShiftKind,
│                                 #   EmployeeComparison (pure comparison rules)
├── parsing/
│   ├── text_chunk.dart           # positioned text (no pdfrx types)
│   ├── roster_parser.dart        # pure-Dart layout parser
│   └── pdf_roster_importer.dart  # pdfrx glyph extraction -> parser
├── data/roster_repository.dart   # Hive persistence (JSON, no codegen)
├── state/roster_controller.dart  # ChangeNotifier: import/selection/errors
├── theme/app_theme.dart          # M3 theme + shift palette
└── ui/                           # home screen + widgets
test/                             # parser/model/widget tests + real fixtures
tool/                             # pure-Dart verification scripts
tools/
├── web_entry.dart                # dart:js_interop bridge (window.parseRoster)
└── build_single_file.py          # assembles dist/shift-calendar.html
web_app/                          # sources for the single-file web build
├── index.template.html, app.css, app.js, icon-180.png
└── vendor/                       # PDF.js (downloaded once, inlined, git-ignored)
dist/shift-calendar.html          # ← the single-file web app (git-ignored)
```

## Web build — one file, no server

`dist/shift-calendar.html` (**~2 MB**) is a **self-contained** build of the same
app: open it directly, email it, or drop it on any static host. Everything is
inlined — the UI (HTML/CSS/JS), PDF.js + its worker, the compiled Dart parser,
an icon and a sample roster. Nothing is fetched at runtime.

```bash
python3 tools/build_single_file.py            # rebuild (needs `dart` on PATH)
```

Two ways to run it:

| How | Command | Notes |
| --- | --- | --- |
| Open the file | double-click `dist/shift-calendar.html` | works offline; `localStorage` may be blocked on `file://` (falls back to in-memory) |
| Serve locally | `python3 -m http.server 8080 --directory dist` → `http://localhost:8080/shift-calendar.html` | persistence works; add `--bind 0.0.0.0` to open it from a phone on the same Wi-Fi |

**Phones / iOS**: the page is responsive (safe-area insets, 44 px targets, 16 px
inputs so Safari doesn't zoom), and ships the `apple-mobile-web-app-*` meta tags
so Safari's *Add to Home Screen* opens it full-screen. The PDF picker is a plain
`<input type="file">`, so it can read a roster straight from the iOS **Files** app.
A native iOS `.ipa` would need macOS + Xcode (`flutter create --platforms=ios .`);
this environment can only verify iOS *Safari* behaviour.

**Drag & drop (desktop)**: drag the roster PDF from the file manager and drop it
anywhere on the window — a full-window drop target fades in while a file is held
over the page, `dragover` calls `preventDefault()` so the browser hands the drop
to the app instead of opening the PDF in a tab, and a non-PDF drop is rejected
with a named error instead of failing silently. Several files at once are fine
(the first PDF wins). `dragenter`/`dragleave` are depth-counted so passing over
child elements doesn't flicker, and `dragend`/`blur`/`Esc` clear the overlay if
it ever gets stranded. The hint line is hidden on touch-only devices
(`@media (hover: none)`), where there is no drag gesture.

### How the web build reuses the app's logic

The compare view is mirrored in `web_app/app.js` (same match rules, same
`--shift-*` palette, same `All / Matches / Differences` filters) and verified by
`node tool/verify_web_comparison.js`.

`tools/web_entry.dart` exposes `window.parseRoster(pagesJson, fileName)` and is
compiled with `dart compile js`. It imports the **same** `lib/parsing` +
`lib/models` sources the Android app uses, so the layout algorithm, the
`22:00→07:00` stand-by rule and the colour mapping cannot drift between
platforms. PDF.js is used only to turn glyphs into positioned words:

```
PDF  →  PDF.js getTextContent()  →  [{w,h,words:[[l,t,r,b,text]…]}]  →  parseRoster()  →  UI
```

Verified in headless Chromium at an iPhone 13 viewport: real signed PDF →
**December 2026, 44 staff**, 31 cells/row, search `11899` → *Nov Sina*, purple
`#E1BEE7` stand-by cell, `#BBDEFB` days off, `#ECEFF1` training, day-detail sheet,
31-row list view, selection restored after reload, zero console errors — and the
same flow works from `file://`.

Drag & drop (Chromium, 1280x800): `dragenter` reveals the overlay (computed
opacity settles at `1`, `aria-hidden="false"`, `pointer-events: none` so the page
underneath stays clickable), `dragover` is `defaultPrevented` so the browser
accepts the drop, `dragleave` and `Esc` hide it again, dropping the bundled
sample PDF imports it (**January 2027, 6 staff, 31 days**), a `.txt` drop shows
*"That file is not a PDF."* naming the file and leaves the loaded roster
untouched, a `.txt` + `.pdf` drop still imports the PDF, and the dropped roster
survives a reload. The empty-state hint renders on a desktop pointer and is
hidden by `@media (hover: none)` on touch-only devices.

## Verify

```bash
flutter analyze                     # 0 issues
dart run tool/verify_parser.dart    # parses the real PDF geometry -> 44 x 31
dart run tool/verify_models.dart    # classification, durations, JSON, comparison
node tool/verify_web_comparison.js  # web compare UI in a headless VM
python3 tools/build_single_file.py  # rebuild the single-file web app
flutter test                        # unit + widget tests
```

`tool/verify_web_comparison.js` loads `web_app/app.js` in a Node VM with a
stubbed DOM/localStorage, restores a two-employee roster and drives the compare
toggle, filter chips, day sheet and swap — useful because the web UI is a
separate implementation from the Flutter widgets.

`tool/verify_*.dart` need no native toolchain, so they also work on machines
without clang/NDK. `flutter test` builds native asset hooks, which on Linux
requires `clang`, `cmake` and `ninja`.

## Build & run (Android)

```bash
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

Notes:

- `pdfrx` ships PDFium through Dart **native assets**; the Android build needs an
  NDK (`sdkmanager "ndk;28.2.13676358"`).
- In debug builds the empty screen offers *Load sample roster (debug)*, which
  parses `assets/sample_roster.pdf` (fictional staff) through the same pdfrx
  pipeline — handy for a smoke test without a real roster.
- Imported PDFs and the parsed roster stay on the device.
