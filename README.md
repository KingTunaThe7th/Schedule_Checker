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
7. **Bus Time** — open the navigation side panel and check the company shuttle
   timetable (PNH ↔ KTI), with optional one-shot alarms on PNH → KTI trips.
   Bus Time works without importing a roster.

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

## Navigation side panel & Bus Time (Android + web)

Both the Flutter app and the web app use a navigation side panel with two
sections: **Shift Calendar** and **Bus Time**. On wide screens (≥ 840 px/dp) the
panel is persistent; on phones it opens as a navigation drawer. Bus Time works
without importing a roster.

**Bus Time** shows the company shuttle schedule from
`COMPANY_SHUTTLE -Schedule-update-09Oct.pdf` (*updated 09 October 2025*),
pinned to Phnom Penh time (the web app reads the same Dart schedule model as
the Flutter app):

- **PNH → KTI** (PDF: `PPIA → TIA`) — 21 departures, 03:30–21:00.
- **KTI → PNH** (PDF: `TIA → PPIA`) — 25 departures.

Only **PNH → KTI** rows have an alarm switch, one per departure. Enabling one
schedules a **one-shot** alert **2 hours before departure**, for the next
occurrence only (today if the alarm time is still ahead, otherwise tomorrow).

- **Android**: high-priority local notification via
  `flutter_local_notifications`, persisted in its own `hive_ce` box. It can
  fire with the app closed. Android 13+ asks for notification permission;
  Android 14+ also asks for *Alarms & reminders* (exact-alarm) permission and
  refuses to schedule an inexact fallback if denied.
- **Web**: notification via the browser Notification API / service worker,
  persisted in `localStorage` (`shiftCalendar.busAlarms.v1`). Web alarms fire
  while the app/page is open; reliable delivery with the app fully closed would
  need a push server. On iPhone/iPad, add the PWA to the Home Screen to receive
  notifications where iOS supports them.

Turning a switch off cancels the pending alarm.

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
│                                 #   EmployeeComparison, ShuttleSchedule
├── parsing/
│   ├── text_chunk.dart           # positioned text (no pdfrx types)
│   ├── roster_parser.dart        # pure-Dart layout parser
│   └── pdf_roster_importer.dart  # pdfrx glyph extraction -> parser
├── data/                         # Hive persistence: roster + shuttle alarms
├── services/bus_alarm_scheduler.dart  # Android local-notification scheduler
├── state/                        # roster + shuttle alarm controllers
├── theme/app_theme.dart          # M3 theme + shift palette
└── ui/                           # home screen, side panel, Bus Time + widgets
test/                             # parser/model/widget tests + real fixtures
tool/                             # pure-Dart verification scripts
tools/
├── web_entry.dart                # dart:js_interop bridge (window.parseRoster)
└── build_single_file.py          # assembles dist/shift-calendar.html
web_app/                          # sources for the cross-device web app
├── index.template.html, app.css, app.js, icon-180.png
├── manifest.webmanifest, sw.template.js, icons/
└── vendor/                       # PDF.js (downloaded once, inlined, git-ignored)
dist/web/                         # ← installable PWA (deploy this folder)
dist/shift-calendar.html          # ← single-file web app (git-ignored)
```

## Web app — Android, iOS, desktop (PWA + single file)

The web app is built from the same `web_app/` sources as two artefacts:

- **`dist/web/`** — an installable **PWA** (manifest, icons, offline service
  worker). Deploy this folder to any HTTPS static host (GitHub Pages, Netlify,
  Cloudflare Pages, etc.) or test locally. It works on Android Chrome, iOS
  Safari (including *Add to Home Screen*), and desktop browsers.
- **`dist/shift-calendar.html`** (**~2 MB**) — one **self-contained** file:
  open it directly, email it, or drop it on any static host. Everything is
  inlined — the UI (HTML/CSS/JS), PDF.js + its worker, the compiled Dart parser,
  an icon and a sample roster. Nothing is fetched at runtime.

```bash
python3 tools/build_single_file.py            # rebuild both (needs `dart` on PATH)
```

**Permanent hosting:** the public repo deploys the PWA to GitHub Pages from
`.github/workflows/pages.yml` on every push to `master`:

**https://kingtunathe7th.github.io/Schedule_Checker/**

No PC or local server needs to stay running. Load the URL once on the device
(the PWA requests persistent browser storage and shows **Available offline** in
the sidebar once the service worker has cached the app shell). After that the
Home Screen app launches from the device cache and keeps working with the host
unreachable. Updates are picked up automatically on a later online launch, and
the cache version changes with every build.

Ways to run it:

| How | Command | Notes |
| --- | --- | --- |
| Deploy PWA | automatic: push to `master` (or run the Pages workflow manually) | live at `https://kingtunathe7th.github.io/Schedule_Checker/` |
| Custom host | upload `dist/web/` to any HTTPS static host | installable, offline, notifications where supported |
| Serve PWA locally | `python3 -m http.server 8080 --directory dist/web` → `http://localhost:8080/` | service worker + offline cache work on `localhost` |
| Phone on same Wi-Fi | `python3 -m http.server 8080 --bind 0.0.0.0 --directory dist/web` | app works over HTTP; PWA install/service worker need HTTPS (or `localhost`) |
| Open single file | double-click `dist/shift-calendar.html` | works offline; `localStorage` may be blocked on `file://` (falls back to in-memory) |

The layout is responsive from 320 px phones through tablets and desktops:
below 840 px the side panel becomes a drawer, at ≥ 840 px it stays visible.
The PWA ships safe-area handling, 44 px touch targets, 16 px inputs (no iOS
Safari zoom), a proper `apple-touch-icon`, full-screen standalone display, a web
app manifest with maskable icons, and a service worker that precaches the app
shell (bypassing the HTTP cache on install so updates are never stale) for
offline use. It asks the browser for persistent storage and shows **Saving
offline copy… → Available offline** in the sidebar when the cache is ready.

**iPhone / iPad one-tap use:** open
`https://kingtunathe7th.github.io/Schedule_Checker/` in Safari, tap
**Share → Add to Home Screen** once (iOS does not allow a website to install
itself with one tap) and open the new Home Screen icon once online so the
offline cache finishes saving. From then on launch it with a single tap — no
computer or local server is involved. To launch straight into Bus Time, open
`?section=bus` before adding it to the Home Screen.
It opens full-screen as a standalone app with the sidebar, Bus Time, offline
cache and a one-tap URL shortcut (`?section=bus` opens Bus Time directly; add
the Home Screen icon from that URL to launch straight into Bus Time). Safari on
iOS shows an in-app install tip until dismissed. On Android/desktop browsers the
install prompt and manifest **Shift Calendar** / **Bus Time** shortcuts are
available.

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
`node tool/verify_web_comparison.js`. Bus Time, the navigation drawer/sidebar,
localStorage alarm persistence and web notification scheduling are verified by
`node tool/verify_web_shuttle.js`.

`tools/web_entry.dart` exposes `window.parseRoster(pagesJson, fileName)` and
`window.shuttleScheduleJson()` and is compiled with `dart compile js`. It
imports the **same** `lib/parsing` + `lib/models` sources the native app uses,
so the layout algorithm, the `22:00→07:00` stand-by rule, the colour mapping
and all 46 shuttle trips cannot drift between platforms. PDF.js is used only to
turn glyphs into positioned words:

```
PDF  →  PDF.js getTextContent()  →  [{w,h,words:[[l,t,r,b,text]…]}]  →  parseRoster()  →  UI
```

Verified in headless Chromium: real signed PDF → **December 2026, 44 staff**,
31 cells/row, search `11899` → *Nov Sina*, purple `#E1BEE7` stand-by cell,
`#BBDEFB` days off, `#ECEFF1` training, day-detail sheet, 31-row list view,
selection restored after reload, zero console errors — and the same flow works
from `file://`. The PWA build was checked at 320/360/390/423/768/839/840/1024/1280
px with no horizontal overflow, the sidebar switches from drawer to persistent
at 840 px, the service worker caches the shell and the app reloads offline.
Bus Time renders 21 alarm switches on PNH → KTI, 0 on KTI → PNH, and both
routes persist their selection; the web alarm test covers permission denial,
one-shot firing and clearing.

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
python3 tools/build_single_file.py  # rebuild dist/web/ PWA + dist/shift-calendar.html
node tool/verify_web_comparison.js  # web compare UI in a headless VM
node tool/verify_web_shuttle.js     # web Bus Time + side panel + alarms in a Node VM
flutter test                        # unit + widget tests
```

`tool/verify_web_comparison.js` loads `web_app/app.js` in a Node VM with a
stubbed DOM/localStorage, restores a two-employee roster and drives the compare
toggle, filter chips, day sheet and swap — useful because the web UI is a
separate implementation from the Flutter widgets.
`tool/verify_web_shuttle.js` loads the compiled Dart shuttle schedule and
exercises route tabs, 21/25 trip counts, alarm toggles, permission denial,
one-shot timer firing, the mobile drawer and `?section=bus` shortcuts.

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
- `flutter_local_notifications` requires `compileSdk 36`, Java 17 and core
  library desugaring (`desugar_jdk_libs:2.1.4`); the manifest declares
  `POST_NOTIFICATIONS`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED`,
  `SCHEDULE_EXACT_ALARM` and the plugin's scheduled-notification receivers.
- In debug builds the empty screen offers *Load sample roster (debug)*, which
  parses `assets/sample_roster.pdf` (fictional staff) through the same pdfrx
  pipeline — handy for a smoke test without a real roster.
- Imported PDFs, the parsed roster and bus alarm selections stay on the device.
