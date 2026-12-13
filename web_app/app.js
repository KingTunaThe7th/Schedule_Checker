/* Shift Calendar — single-file web app.
 *
 * Parsing is NOT re-implemented here: PDF.js only extracts positioned words,
 * and `window.parseRoster` (compiled from lib/parsing/roster_parser.dart via
 * dart2js) does the roster parsing and shift classification, so the web build
 * and the Android app share one implementation.
 */
(function () {
  'use strict';

  var MONTHS = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];
  var WEEKDAYS_SHORT = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  var WEEKDAYS_LONG = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];

  var KIND_CLASS = {
    work: '',
    dayOff: 'off',
    standby: 'standby',
    training: 'other',
    unknown: 'other'
  };
  var KIND_LABEL = {
    work: 'Work shift',
    dayOff: 'Day off',
    standby: 'Stand-by',
    training: 'Training',
    unknown: 'Other'
  };

  var ICONS = {
    calendar:
      'M19 3h-1V1h-2v2H8V1H6v2H5a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V5a2 2 0 0 0-2-2Zm0 18H5V9h14v12Z',
    upload:
      'M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8l-6-6Zm-1 7V3.5L18.5 9H13ZM12 18l-4-4h2.5v-3h3v3H16l-4 4Z',
    search:
      'M15.5 14h-.79l-.28-.27a6.5 6.5 0 1 0-.7.7l.27.28v.79l5 4.99L20.49 19l-4.99-5Zm-6 0A4.5 4.5 0 1 1 14 9.5 4.5 4.5 0 0 1 9.5 14Z',
    down: 'M7 10l5 5 5-5H7Z',
    grid: 'M3 3h8v8H3V3Zm10 0h8v8h-8V3ZM3 13h8v8H3v-8Zm10 0h8v8h-8v-8Z',
    list: 'M3 5h18v3H3V5Zm0 5.5h18v3H3v-3ZM3 16h18v3H3v-3Z',
    moon: 'M12 3a9 9 0 1 0 9 9 7 7 0 0 1-9-9Z',
    sun:
      'M11 1h2v3h-2V1Zm0 19h2v3h-2v-3ZM1 11h3v2H1v-2Zm19 0h3v2h-3v-2ZM3.5 5.2l2.1-1.4 1.7 2.6-2.1 1.4-1.7-2.6Zm13.2 12.4 2.1-1.4 1.7 2.6-2.1 1.4-1.7-2.6ZM20.5 5.2l1.7 2.6-2.1 1.4-1.7-2.6 2.1-1.4ZM5.6 17.6l-1.7 2.6 2.1 1.4 1.7-2.6-2.1-1.4ZM12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10Z',
    school:
      'M12 3 1 9l11 6 9-4.91V17h2V9L12 3ZM5 13.18v3.64L12 21l7-4.18v-3.64L12 17l-7-3.82Z',
    clock:
      'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20Zm1 11h5v-2h-4V7h-2v6h1Z',
    work:
      'M20 7h-4V5a2 2 0 0 0-2-2h-4a2 2 0 0 0-2 2v2H4a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V9a2 2 0 0 0-2-2Zm-6 0h-4V5h4v2Z',
    error: 'M12 2 1 21h22L12 2Zm1 15h-2v-2h2v2Zm0-4h-2V9h2v4Z',
    refresh:
      'M17.65 6.35A7.96 7.96 0 0 0 12 4a8 8 0 1 0 7.73 10h-2.08A6 6 0 1 1 12 6c1.66 0 3.14.69 4.22 1.78L13 11h7V4l-2.35 2.35Z',
    close:
      'M19 6.41 17.59 5 12 10.59 6.41 5 5 6.41 10.59 12 5 17.59 6.41 19 12 13.41 17.59 19 19 17.59 13.41 12 19 6.41Z',
    check: 'M9 16.17 4.83 12l-1.42 1.41L9 19 21 7l-1.41-1.41L9 16.17Z',
    compare:
      'M9.01 14H2v2h7.01v3L13 15l-3.99-4v3ZM14.99 13v-3H22V8h-7.01V5L11 9l3.99 4Z',
    swap:
      'M6.99 11 3 15l3.99 4v-3H14v-2H6.99v-3ZM21 9l-3.99-4v3H10v2h7.01v3L21 9Z',
    note:
      'M17 3h-1V1h-2v2H8V1H6v2H5a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V5a2 2 0 0 0-2-2Zm0 18H5V9h14v12Zm-2-9H7v2h8v-2Zm0 4H7v2h8v-2Z'
  };

  function icon(name, cls) {
    return (
      '<svg viewBox="0 0 24 24" aria-hidden="true"' +
      (cls ? ' class="' + cls + '"' : '') +
      '><path d="' + ICONS[name] + '"/></svg>'
    );
  }

  function esc(value) {
    return String(value == null ? '' : value)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function pad2(n) {
    return (n < 10 ? '0' : '') + n;
  }

  function hhmm(minutes) {
    var m = ((minutes % 1440) + 1440) % 1440;
    return pad2(Math.floor(m / 60)) + ':' + pad2(m % 60);
  }

  function round2(n) {
    return Math.round(n * 100) / 100;
  }

  var STORAGE_ROSTER = 'shiftCalendar.roster.v1';
  var STORAGE_SELECTION = 'shiftCalendar.selectedPayrollNo.v1';
  var STORAGE_COMPARE = 'shiftCalendar.comparePayrollNo.v1';

  function store(key, value) {
    try {
      if (value === null || value === undefined) {
        localStorage.removeItem(key);
      } else {
        localStorage.setItem(key, value);
      }
    } catch (e) {
      /* private mode or file:// — persistence is best effort */
    }
  }

  function restoreKey(key) {
    try {
      return localStorage.getItem(key);
    } catch (e) {
      return null;
    }
  }

  var state = {
    roster: null,
    selected: null,
    compare: null,
    view: 'grid',
    compareFilter: 'all',
    busy: false,
    error: null,
    // { type: 'search', target } | { type: 'detail', day }
    // | { type: 'compare-detail', day }
    sheet: null,
    lastFile: null
  };

  // ---------------------------------------------------------------- pdf ----

  function installWorker() {
    var holder = document.getElementById('pdf-worker-b64');
    if (!holder || !window.pdfjsLib) return;
    try {
      var b64 = (holder.textContent || '').replace(/\s+/g, '');
      var binary = atob(b64);
      var bytes = new Uint8Array(binary.length);
      for (var i = 0; i < binary.length; i++) {
        bytes[i] = binary.charCodeAt(i);
      }
      window.pdfjsLib.GlobalWorkerOptions.workerSrc = URL.createObjectURL(
        new Blob([bytes], { type: 'text/javascript' })
      );
    } catch (e) {
      /* worker unavailable: PDF.js falls back to the main thread */
    }
  }

  async function extractPages(bytes) {
    var doc = await window.pdfjsLib.getDocument({
      data: bytes,
      isEvalSupported: false,
      useSystemFonts: true
    }).promise;
    try {
      var pages = [];
      for (var p = 1; p <= doc.numPages; p++) {
        var page = await doc.getPage(p);
        var viewport = page.getViewport({ scale: 1 });
        var content = await page.getTextContent();
        var words = [];
        var items = content.items || [];
        for (var i = 0; i < items.length; i++) {
          var item = items[i];
          if (!item.str || !item.str.trim()) continue;
          var tr = window.pdfjsLib.Util.transform(
            viewport.transform,
            item.transform
          );
          var height = Math.hypot(tr[2], tr[3]) || 1;
          var left = tr[4];
          var right = left + (item.width || 0) * viewport.scale;
          words.push([
            round2(left),
            round2(tr[5] - height * 0.8),
            round2(right),
            round2(tr[5] + height * 0.2),
            item.str
          ]);
        }
        pages.push({
          w: round2(viewport.width),
          h: round2(viewport.height),
          words: words
        });
        page.cleanup();
      }
      return pages;
    } finally {
      doc.destroy();
    }
  }

  // -------------------------------------------------------------- import ----

  async function importBytes(bytes, fileName) {
    if (state.busy) return;
    state.busy = true;
    state.error = null;
    state.lastFile = { name: fileName, bytes: bytes };
    render();
    try {
      var pages = await extractPages(bytes);
      var result = JSON.parse(window.parseRoster(JSON.stringify(pages), fileName));
      if (result.ok) {
        state.roster = result.roster;
        state.error = null;
        ensureSelection();
        ensureCompare();
        persist();
      } else {
        state.error = { message: result.message, details: result.details };
      }
    } catch (error) {
      state.error = {
        message: 'Could not read this PDF.',
        details: String((error && error.message) || error)
      };
    } finally {
      state.busy = false;
      render();
    }
  }

  function importSample() {
    var holder = document.getElementById('sample-pdf-b64');
    if (!holder) return;
    var b64 = (holder.textContent || '').replace(/\s+/g, '');
    var binary = atob(b64);
    var bytes = new Uint8Array(binary.length);
    for (var i = 0; i < binary.length; i++) {
      bytes[i] = binary.charCodeAt(i);
    }
    importBytes(bytes, 'sample_roster.pdf');
  }

  function persist() {
    if (!state.roster) {
      store(STORAGE_ROSTER, null);
      store(STORAGE_SELECTION, null);
      store(STORAGE_COMPARE, null);
      return;
    }
    store(STORAGE_ROSTER, JSON.stringify(state.roster));
    store(STORAGE_SELECTION, state.selected);
    store(STORAGE_COMPARE, state.compare);
  }

  function restore() {
    var raw = restoreKey(STORAGE_ROSTER);
    if (!raw) return;
    try {
      var roster = JSON.parse(raw);
      if (roster && roster.employees && roster.employees.length) {
        state.roster = roster;
        state.selected = restoreKey(STORAGE_SELECTION);
        state.compare = restoreKey(STORAGE_COMPARE);
        ensureSelection();
        ensureCompare();
      }
    } catch (e) {
      store(STORAGE_ROSTER, null);
    }
  }

  // ------------------------------------------------------------ derived ----

  function employees() {
    if (!state.roster) return [];
    return state.roster.employees.slice().sort(function (a, b) {
      var na = parseInt(a.number, 10);
      var nb = parseInt(b.number, 10);
      if (!isNaN(na) && !isNaN(nb) && na !== nb) return na - nb;
      return String(a.name).localeCompare(String(b.name));
    });
  }

  function employeeByPayroll(payrollNo) {
    var list = employees();
    for (var i = 0; i < list.length; i++) {
      if (list[i].payrollNo === payrollNo) return list[i];
    }
    return null;
  }

  function currentEmployee() {
    return employeeByPayroll(state.selected) || employees()[0] || null;
  }

  function ensureSelection() {
    if (!state.roster) {
      state.selected = null;
      return;
    }
    var found = employeeByPayroll(state.selected);
    if (found) return;
    var list = employees();
    state.selected = list.length ? list[0].payrollNo : null;
  }

  function compareEmployee() {
    var candidate = employeeByPayroll(state.compare);
    if (!candidate) return null;
    var primary = currentEmployee();
    if (primary && candidate.payrollNo === primary.payrollNo) return null;
    return candidate;
  }

  function ensureCompare() {
    if (!state.compare) return;
    var candidate = employeeByPayroll(state.compare);
    var primary = currentEmployee();
    if (!candidate || !primary || candidate.payrollNo === primary.payrollNo) {
      state.compare = null;
    }
  }

  function selectEmployee(payrollNo, target) {
    state.sheet = null;
    if (payrollNo) {
      if (target === 'right') {
        if (payrollNo !== state.selected) state.compare = payrollNo;
      } else {
        // Picking the compared employee as the main one swaps the two sides
        // instead of showing the same person twice.
        if (payrollNo === state.compare) state.compare = state.selected;
        state.selected = payrollNo;
      }
      ensureCompare();
      persist();
    }
    render();
  }

  function toggleCompare() {
    if (state.compare) {
      state.compare = null;
      persist();
      render();
      return;
    }
    var primary = currentEmployee();
    var list = employees();
    for (var i = 0; i < list.length; i++) {
      if (!primary || list[i].payrollNo !== primary.payrollNo) {
        state.compare = list[i].payrollNo;
        persist();
        render();
        return;
      }
    }
  }

  function swapComparison() {
    var primary = currentEmployee();
    var other = compareEmployee();
    if (!primary || !other) return;
    state.selected = other.payrollNo;
    state.compare = primary.payrollNo;
    persist();
    render();
  }

  function daysInMonth(roster) {
    return new Date(roster.year, roster.month, 0).getDate();
  }

  function firstWeekdayIndex(roster) {
    return (new Date(roster.year, roster.month - 1, 1).getDay() + 6) % 7;
  }

  function shiftsOf(employee) {
    return (employee && employee.shifts) || {};
  }

  function countKind(employee, kind) {
    var shifts = shiftsOf(employee);
    var total = 0;
    for (var day in shifts) {
      if (shifts[day] && shifts[day].kind === kind) total++;
    }
    return total;
  }

  function durationMinutes(shift) {
    if (shift.start == null || shift.end == null) return null;
    var delta = (((shift.end - shift.start) % 1440) + 1440) % 1440;
    return delta === 0 ? 1440 : delta;
  }

  function totalHours(employee) {
    var shifts = shiftsOf(employee);
    var minutes = 0;
    for (var day in shifts) {
      var value = durationMinutes(shifts[day]);
      if (value !== null) minutes += value;
    }
    return minutes / 60;
  }

  function durationLabel(shift) {
    var minutes = durationMinutes(shift);
    if (minutes === null) return '';
    var hours = Math.floor(minutes / 60);
    var rest = minutes % 60;
    if (hours === 0) return rest + 'm';
    if (rest === 0) return hours + 'h';
    return hours + 'h ' + rest + 'm';
  }

  function timeLabel(shift) {
    if (shift.start == null || shift.end == null) return shift.raw || '';
    var crossing = shift.end < shift.start;
    return hhmm(shift.start) + ' → ' + hhmm(shift.end) + (crossing ? ' (+1d)' : '');
  }

  function shortLabel(shift) {
    switch (shift.kind) {
      case 'dayOff':
        return 'OFF';
      case 'training':
        return 'TRN';
      case 'standby':
        return shift.start == null ? shift.raw || '' : hhmm(shift.start);
      default:
        return shift.raw || '–';
    }
  }

  function formatImported(value) {
    var date = new Date(value);
    if (isNaN(date.getTime())) return '';
    return (
      date.getDate() + ' ' + MONTHS[date.getMonth()] + ' ' + date.getFullYear() +
      ', ' + pad2(date.getHours()) + ':' + pad2(date.getMinutes())
    );
  }

  function menuLabel(employee) {
    return employee.number + ' · ' + (employee.name || employee.payrollNo) +
      ' · #' + employee.payrollNo;
  }

  function isToday(roster, day) {
    var now = new Date();
    return (
      now.getFullYear() === roster.year &&
      now.getMonth() + 1 === roster.month &&
      now.getDate() === day
    );
  }

  // Mirrors lib/models/employee_comparison.dart: same category and same range
  // (non-ranged cells compare by their normalised text).
  function sameShift(left, right) {
    if (!left || !right) return false;
    if (left.kind !== right.kind) return false;
    if (
      left.start != null &&
      left.end != null &&
      right.start != null &&
      right.end != null
    ) {
      return left.start === right.start && left.end === right.end;
    }
    return (
      String(left.raw || '').toLowerCase() ===
      String(right.raw || '').toLowerCase()
    );
  }

  function compareStatus(left, right) {
    if (!left && !right) return 'bothMissing';
    var leftOff = !left || left.kind === 'dayOff';
    var rightOff = !right || right.kind === 'dayOff';
    if (leftOff && rightOff) return 'bothOff';
    if (leftOff) return 'rightWorksLeftOff';
    if (rightOff) return 'leftWorksRightOff';
    return sameShift(left, right) ? 'sameShift' : 'differentShift';
  }

  function isMatchStatus(status) {
    return status === 'sameShift' || status === 'bothOff';
  }

  function comparisonStats(roster, left, right) {
    var total = daysInMonth(roster);
    var leftShifts = shiftsOf(left);
    var rightShifts = shiftsOf(right);
    var stats = {
      rows: [],
      sameShift: 0,
      bothOff: 0,
      differentShift: 0,
      leftWorksRightOff: 0,
      rightWorksLeftOff: 0,
      bothMissing: 0,
      matches: 0,
      differences: 0
    };
    for (var day = 1; day <= total; day++) {
      var l = leftShifts[day] || null;
      var r = rightShifts[day] || null;
      var status = compareStatus(l, r);
      var matches = isMatchStatus(status);
      stats.rows.push({
        day: day,
        left: l,
        right: r,
        status: status,
        matches: matches
      });
      stats[status] += 1;
      if (matches) stats.matches += 1;
      else if (status !== 'bothMissing') stats.differences += 1;
    }
    return stats;
  }

  function roundedHours(employee) {
    var hours = totalHours(employee);
    return String(Math.round(hours * 10) / 10).replace(/\.0$/, '');
  }

  // ------------------------------------------------------------- render ----

  function render() {
    var root = document.getElementById('root');
    var html = '';
    if (state.busy) {
      html += '<div class="progress" role="progressbar" aria-label="Reading PDF"></div>';
    }
    html += appbar();
    html += '<main class="container">';
    if (state.error) html += errorBanner();
    html += state.roster ? rosterView() : emptyState();
    html += '</main>';
    html += sheetHtml();
    html += '<input id="file-input" type="file" accept="application/pdf" hidden>';
    root.innerHTML = html;

    if (state.sheet && state.sheet.type === 'search') {
      refreshSearch();
      if (state.focusSearch) {
        state.focusSearch = false;
        var input = document.getElementById('employee-search');
        if (input) input.focus();
      }
    }
  }

  function appbar() {
    var comparing = !!compareEmployee();
    var canCompare = !!(state.roster && state.roster.employees.length > 1);
    return (
      '<header class="appbar"><h1>Shift Calendar</h1>' +
      (canCompare
        ? '<button class="icon-btn" data-action="compare" aria-label="' +
          (comparing ? 'Exit comparison' : 'Compare two employees') + '"' +
          (state.busy ? ' disabled' : '') + '>' +
          icon(comparing ? 'close' : 'compare') + '</button>'
        : '') +
      '<button class="icon-btn" data-action="import" aria-label="Import roster PDF"' +
      (state.busy ? ' disabled' : '') +
      '>' + icon('upload') + '</button></header>'
    );
  }

  function errorBanner() {
    var error = state.error;
    return (
      '<div class="error" role="alert">' +
      '<div class="title">' + icon('error') + '<span>' + esc(error.message) + '</span>' +
      '<button class="icon-btn" data-action="dismiss" aria-label="Dismiss">' +
      icon('close') + '</button></div>' +
      (error.details ? '<p class="details">' + esc(error.details) + '</p>' : '') +
      (state.lastFile
        ? '<div class="actions"><button class="btn secondary" data-action="retry">' +
          icon('refresh') + 'Try again</button></div>'
        : '') +
      '</div>'
    );
  }

  function emptyState() {
    return (
      '<section class="empty">' +
      '<div class="circle">' + icon('note') + '</div>' +
      '<h2>No roster yet</h2>' +
      '<p>Import the monthly work-schedule PDF to see an employee shift ' +
      'calendar. The file is read on this device and never uploaded.</p>' +
      '<button class="btn" data-action="import">' + icon('upload') +
      'Import roster PDF</button>' +
      '<button class="btn text" data-action="sample">Load sample roster</button>' +
      '<p class="hint">or drag a PDF onto this window</p>' +
      '</section>'
    );
  }

  function rosterView() {
    var roster = state.roster;
    var employee = currentEmployee();
    var other = compareEmployee();
    var html = headerCard(roster);
    if (employee) {
      html += selectorButton(employee, 'left');
      if (other) {
        html += selectorButton(other, 'right');
        html += compareSummaryCard(employee, other);
        html += toolbar(true);
        html += legend();
        html += compareView(employee, other);
      } else {
        if (roster.employees.length > 1) {
          html +=
            '<div class="compare-launch"><button class="btn text" ' +
            'data-action="compare">' + icon('compare') +
            'Compare with another employee</button></div>';
        }
        html += summaryCard(employee);
        html += toolbar(false);
        html += legend();
        html += state.view === 'grid'
          ? monthGrid(roster, employee)
          : monthList(roster, employee);
      }
    }
    return html;
  }

  function headerCard(roster) {
    return (
      '<section class="card">' +
      '<div class="roster-head">' + icon('calendar') +
      '<h2>' + esc(MONTHS[roster.month - 1] + ' ' + roster.year) + '</h2>' +
      '<span class="staff-pill">' + roster.employees.length + ' staff</span></div>' +
      '<p class="meta">' + esc(roster.fileName) + '<br>Imported ' +
      esc(formatImported(roster.importedAt)) + '</p>' +
      '<div class="actions"><button class="btn text" data-action="remove">' +
      'Remove saved roster</button></div>' +
      '</section>'
    );
  }

  function selectorButton(employee, target) {
    var side = target === 'right' ? 'right' : 'left';
    var label = side === 'right' ? 'Compare with' : 'Find employee';
    return (
      '<button class="selector" data-action="search" data-target="' + side +
      '" aria-haspopup="dialog">' +
      icon('search') +
      '<span class="text"><span class="label">' + label + '</span>' +
      '<span class="value">' + esc(menuLabel(employee)) + '</span></span>' +
      icon('down') + '</button>'
    );
  }

  function chip(color, iconName, text) {
    return (
      '<span class="chip" style="background:' + color + '">' +
      icon(iconName) + esc(text) + '</span>'
    );
  }

  function summaryCard(employee) {
    var hours = totalHours(employee);
    var hoursText = String(Math.round(hours * 10) / 10).replace(/\.0$/, '');
    var initial = (employee.name || employee.payrollNo || '?')
      .charAt(0)
      .toUpperCase();
    return (
      '<section class="card">' +
      '<div class="identity"><div class="avatar">' + esc(initial) + '</div>' +
      '<div><p class="name">' + esc(employee.name || employee.payrollNo) + '</p>' +
      '<p class="sub">Employee no. ' + esc(employee.number) + ' · Payroll ' +
      esc(employee.payrollNo) + '</p></div></div>' +
      '<div class="chips">' +
      chip('var(--shift-work)', 'work', countKind(employee, 'work') + ' work') +
      chip('var(--shift-off)', 'sun', countKind(employee, 'dayOff') + ' off') +
      chip('var(--shift-standby)', 'moon', countKind(employee, 'standby') + ' stand-by') +
      chip('var(--shift-other)', 'school', countKind(employee, 'training') + ' training') +
      chip('#eef1f5', 'clock', hoursText + ' h scheduled') +
      '</div></section>'
    );
  }

  function toolbar(comparing) {
    if (comparing) {
      return '<div class="toolbar"><h3>Side-by-side</h3></div>';
    }
    return (
      '<div class="toolbar"><h3>Daily shifts</h3>' +
      '<div class="segmented" role="group" aria-label="View">' +
      '<button data-action="view-grid" aria-label="Calendar grid" aria-pressed="' +
      (state.view === 'grid') + '">' + icon('grid') + '</button>' +
      '<button data-action="view-list" aria-label="List" aria-pressed="' +
      (state.view === 'list') + '">' + icon('list') + '</button>' +
      '</div></div>'
    );
  }

  function legendItem(color, label) {
    return (
      '<span><span class="swatch" style="background:' + color + '"></span>' +
      esc(label) + '</span>'
    );
  }

  function legend() {
    return (
      '<div class="legend">' +
      legendItem('var(--shift-work)', 'Work shift') +
      legendItem('var(--shift-off)', 'Day off') +
      legendItem('var(--shift-standby)', 'Stand-by') +
      legendItem('var(--shift-other)', 'Training (TRN)') +
      '</div>'
    );
  }

  function comparePerson(employee, role) {
    var name = employee.name || employee.payrollNo;
    var initial = String(name || '?').charAt(0).toUpperCase();
    return (
      '<div class="compare-person">' +
      '<span class="role">' + role + '</span>' +
      '<span class="avatar">' + esc(initial) + '</span>' +
      '<b>' + esc(name) + '</b>' +
      '<small>#' + esc(employee.payrollNo) + ' · ' +
      roundedHours(employee) + ' h</small>' +
      '</div>'
    );
  }

  function compareSummaryCard(employee, other) {
    var stats = comparisonStats(state.roster, employee, other);
    return (
      '<section class="card">' +
      '<div class="compare-head">' +
      comparePerson(employee, 'A') +
      '<button class="icon-btn swap" data-action="swap" aria-label="Swap employees">' +
      icon('swap') + '</button>' +
      comparePerson(other, 'B') +
      '</div>' +
      '<div class="chips">' +
      chip('var(--shift-work)', 'check', stats.sameShift + ' identical') +
      chip('var(--shift-off)', 'sun', stats.bothOff + ' both off') +
      chip('var(--shift-other)', 'swap', stats.differences + ' differ') +
      '</div>' +
      (stats.leftWorksRightOff > 0 || stats.rightWorksLeftOff > 0
        ? '<p class="compare-note">' + stats.leftWorksRightOff +
          ' day(s) only A has a shift · ' + stats.rightWorksLeftOff +
          ' only B</p>'
        : '') +
      '</section>'
    );
  }

  function compareShiftText(shift) {
    if (!shift) return 'no shift';
    return shift.start != null && shift.end != null
      ? timeLabel(shift)
      : shift.raw;
  }

  // ------------------------------------------------------------- views ----

  function monthGrid(roster, employee) {
    var total = daysInMonth(roster);
    var lead = firstWeekdayIndex(roster);
    var shifts = shiftsOf(employee);
    var html =
      '<div class="weekdays">' +
      WEEKDAYS_SHORT.map(function (day) {
        return '<span>' + day + '</span>';
      }).join('') +
      '</div><div class="grid">';

    for (var blank = 0; blank < lead; blank++) {
      html += '<div class="cell blank"></div>';
    }

    for (var day = 1; day <= total; day++) {
      var shift = shifts[day];
      var kind = shift ? shift.kind : null;
      var classes = 'cell' + (kind ? ' ' + KIND_CLASS[kind] : '');
      if (isToday(roster, day)) classes += ' today';
      var code = '';
      if (shift) {
        code =
          shift.start != null && shift.end != null
            ? '<span class="code">' + hhmm(shift.start) + '<br>' +
              hhmm(shift.end) + '</span>'
            : '<span class="code">' + esc(shortLabel(shift)) + '</span>';
      }
      var badge =
        kind === 'standby' ? icon('moon') : kind === 'dayOff' ? icon('sun') : '';
      html +=
        '<button class="' + classes + '" data-action="day" data-day="' + day + '"' +
        (shift ? '' : ' disabled') +
        ' aria-label="' +
        esc(day + ', ' + (shift ? shift.raw : 'no shift')) + '">' +
        '<span class="day">' + day + badge + '</span>' + code + '</button>';
    }

    var remainder = (7 - ((lead + total) % 7)) % 7;
    for (var tail = 0; tail < remainder; tail++) {
      html += '<div class="cell blank"></div>';
    }
    return html + '</div>';
  }

  function monthList(roster, employee) {
    var total = daysInMonth(roster);
    var lead = firstWeekdayIndex(roster);
    var shifts = shiftsOf(employee);
    var html = '<div class="list">';

    for (var day = 1; day <= total; day++) {
      var shift = shifts[day];
      var kind = shift ? shift.kind : null;
      var classes = 'row' + (kind ? ' ' + KIND_CLASS[kind] : '');
      if (isToday(roster, day)) classes += ' today';

      var subtitle = [];
      if (kind) subtitle.push(KIND_LABEL[kind]);
      if (shift && shift.start != null && shift.end != null) {
        subtitle.push(durationLabel(shift));
      }
      var trailing =
        kind === 'standby' ? 'moon'
        : kind === 'dayOff' ? 'sun'
        : kind === 'training' ? 'school'
        : 'work';

      html +=
        '<button class="' + classes + '" data-action="day" data-day="' + day + '">' +
        '<span class="date"><strong>' + day + '</strong><small>' +
        WEEKDAYS_SHORT[(lead + day - 1) % 7] + '</small></span>' +
        '<span class="main"><span class="title">' +
        esc(shift ? timeLabel(shift) : 'No shift') + '</span>' +
        '<span class="sub">' + esc(subtitle.join(' · ')) + '</span></span>' +
        (shift ? icon(trailing) : '') + '</button>';
    }
    return html + '</div>';
  }

  function shiftPill(shift) {
    if (!shift) {
      return '<span class="shift-pill missing">—</span>';
    }
    var kind = shift.kind;
    var cls = kind === 'work' ? 'work' : KIND_CLASS[kind] || 'other';
    var label = shift.start != null && shift.end != null
      ? hhmm(shift.start) + '–' + hhmm(shift.end)
      : shortLabel(shift);
    return '<span class="shift-pill ' + cls + '">' + esc(label) + '</span>';
  }

  function filterChip(value, label) {
    return (
      '<button class="filter-chip" data-action="compare-filter" data-filter="' +
      value + '" aria-pressed="' + (state.compareFilter === value) + '">' +
      esc(label) + '</button>'
    );
  }

  function compareRow(row, employee, other) {
    var date = new Date(state.roster.year, state.roster.month - 1, row.day);
    var weekday = WEEKDAYS_SHORT[(date.getDay() + 6) % 7];
    var nameA = employee.name || employee.payrollNo;
    var nameB = other.name || other.payrollNo;
    var match = row.matches;
    var label =
      'Day ' + row.day + ' ' + weekday + ', ' + nameA + ': ' +
      compareShiftText(row.left) + ', ' + nameB + ': ' +
      compareShiftText(row.right) + ', ' + (match ? 'matches' : 'differs');
    var bothMissing = row.status === 'bothMissing';
    var classes =
      'compare-row' +
      (bothMissing ? ' empty' : '') +
      (isToday(state.roster, row.day) ? ' today' : '');
    return (
      '<button class="' + classes +
      '" data-action="compare-day" data-day="' + row.day + '" aria-label="' +
      esc(label) + '"><span class="date"><strong>' + row.day +
      '</strong><small>' + weekday + '</small></span>' +
      shiftPill(row.left) +
      '<span class="match ' +
      (match ? 'yes' : bothMissing ? 'none' : 'no') + '">' +
      (bothMissing ? '–' : icon(match ? 'check' : 'swap')) + '</span>' +
      shiftPill(row.right) + '</button>'
    );
  }

  function compareView(employee, other) {
    var stats = comparisonStats(state.roster, employee, other);
    var filter = state.compareFilter;
    var rows = stats.rows.filter(function (row) {
      if (filter === 'matches') return row.matches;
      if (filter === 'differences') {
        return !row.matches && row.status !== 'bothMissing';
      }
      return true;
    });
    var html =
      '<div class="compare-filters" role="group" aria-label="Comparison filter">' +
      filterChip('all', 'All ' + stats.rows.length) +
      filterChip('matches', 'Matches ' + stats.matches) +
      filterChip('differences', 'Differences ' + stats.differences) +
      '</div>';
    if (!rows.length) {
      return html + '<p class="count">No days match this filter.</p>';
    }
    html += '<div class="compare-list">';
    rows.forEach(function (row) {
      html += compareRow(row, employee, other);
    });
    return html + '</div>';
  }

  // ------------------------------------------------------------ sheets ----

  function sheetHtml() {
    if (!state.sheet) return '';
    if (state.sheet.type === 'search') {
      return (
        '<div class="scrim" data-action="scrim">' +
        '<div class="sheet" role="dialog" aria-modal="true" aria-label="' +
        (state.sheet.target === 'right' ? 'Compare with' : 'Find employee') + '">' +
        '<div class="handle"></div><div class="sheet-body">' +
        '<div class="search">' + icon('search') +
        '<input id="employee-search" type="search" autocomplete="off" ' +
        'enterkeyhint="search" aria-label="Search employees" ' +
        'placeholder="Name, employee no. or payroll no."></div>' +
        '<p class="count" id="employee-count"></p>' +
        '<div class="employees" id="employee-list"></div>' +
        '</div></div></div>'
      );
    }
    if (state.sheet.type === 'detail') return detailSheet();
    if (state.sheet.type === 'compare-detail') return compareDetailSheet();
    return '';
  }

  function kvRow(label, value) {
    return (
      '<div class="kv"><span class="k">' + esc(label) + '</span>' +
      '<span class="v">' + esc(value) + '</span></div>'
    );
  }

  function detailSheet() {
    var roster = state.roster;
    var employee = currentEmployee();
    var day = state.sheet.day;
    var shift = employee && shiftsOf(employee)[day];
    if (!shift) return '';

    var kind = shift.kind;
    var backgrounds = {
      work: 'var(--shift-work)',
      dayOff: 'var(--shift-off)',
      standby: 'var(--shift-standby)',
      training: 'var(--shift-other)',
      unknown: 'var(--shift-other)'
    };
    var background = backgrounds[kind] || backgrounds.work;
    var date = new Date(roster.year, roster.month - 1, day);
    var weekday = WEEKDAYS_LONG[(date.getDay() + 6) % 7];

    var rows = kvRow('Shift code', shift.raw);
    if (shift.start != null && shift.end != null) {
      rows += kvRow('Time', timeLabel(shift));
      rows += kvRow('Duration', durationLabel(shift));
    }
    rows += kvRow('Category', KIND_LABEL[kind] || '');

    var notice =
      kind === 'dayOff' ? 'Day off - no shift scheduled'
      : kind === 'standby' ? 'Stand-by / night shift'
      : kind === 'training' ? 'Training day'
      : 'Scheduled work shift';

    return (
      '<div class="scrim" data-action="scrim">' +
      '<div class="sheet" role="dialog" aria-modal="true" aria-label="Shift details">' +
      '<div class="handle"></div><div class="sheet-body">' +
      '<div class="detail-head"><div class="detail-day" style="background:' +
      background + '">' + day + '</div>' +
      '<div><h3>' +
      esc(weekday + ', ' + day + ' ' + MONTHS[roster.month - 1] + ' ' + roster.year) +
      '</h3><p>' + esc((employee.name || '') + ' · #' + employee.payrollNo) +
      '</p></div></div>' + rows +
      '<div class="notice" style="background:' + background + '">' +
      icon('note') + '<span>' + esc(notice) + '</span></div>' +
      '</div></div></div>'
    );
  }

  function compareDetailSheet() {
    var roster = state.roster;
    var employee = currentEmployee();
    var other = compareEmployee();
    var day = state.sheet.day;
    if (!employee || !other) return '';

    var left = shiftsOf(employee)[day] || null;
    var right = shiftsOf(other)[day] || null;
    var status = compareStatus(left, right);
    var match = isMatchStatus(status);
    var date = new Date(roster.year, roster.month - 1, day);
    var weekday = WEEKDAYS_LONG[(date.getDay() + 6) % 7];
    var nameA = employee.name || employee.payrollNo;
    var nameB = other.name || other.payrollNo;
    var notice =
      status === 'sameShift' ? 'Identical shift'
      : status === 'bothOff' ? 'Both employees are off'
      : status === 'differentShift' ? 'Different shifts'
      : status === 'leftWorksRightOff' ? 'Only ' + nameA + ' has a shift'
      : status === 'rightWorksLeftOff' ? 'Only ' + nameB + ' has a shift'
      : 'No shift for either employee';

    return (
      '<div class="scrim" data-action="scrim">' +
      '<div class="sheet" role="dialog" aria-modal="true" aria-label="Comparison details">' +
      '<div class="handle"></div><div class="sheet-body">' +
      '<div class="detail-head"><div class="detail-day">' + day + '</div>' +
      '<div><h3>' + esc(weekday + ', ' + day + ' ' +
        MONTHS[roster.month - 1] + ' ' + roster.year) + '</h3>' +
      '<p>A · B comparison</p></div></div>' +
      comparePersonDetail(employee, 'A', left) +
      comparePersonDetail(other, 'B', right) +
      '<div class="notice' + (match ? ' match' : '') + '">' +
      icon(match ? 'check' : 'swap') + '<span>' + esc(notice) + '</span></div>' +
      '</div></div></div>'
    );
  }

  function comparePersonDetail(employee, role, shift) {
    var rows = kvRow('Shift code', shift ? shift.raw : 'No shift');
    if (shift && shift.start != null && shift.end != null) {
      rows += kvRow('Time', timeLabel(shift));
      rows += kvRow('Duration', durationLabel(shift));
    }
    if (shift) rows += kvRow('Category', KIND_LABEL[shift.kind] || '');
    return (
      '<div class="compare-detail"><p class="who"><span class="role">' + role +
      '</span><b>' + esc(employee.name || employee.payrollNo) + '</b><small>#' +
      esc(employee.payrollNo) + '</small></p>' + rows + '</div>'
    );
  }

  function matchesQuery(employee, query) {
    if (!query) return true;
    var haystack = (employee.name + ' ' + employee.number + ' ' + employee.payrollNo)
      .toLowerCase()
      .replace(/\s+/g, ' ');
    return haystack.indexOf(query) !== -1;
  }

  function refreshSearch() {
    var input = document.getElementById('employee-search');
    var list = document.getElementById('employee-list');
    var count = document.getElementById('employee-count');
    if (!input || !list || !count) return;

    var target = (state.sheet && state.sheet.target) || 'left';
    var exclude = target === 'right' ? state.selected : state.compare;
    var query = (input.value || '').trim().toLowerCase().replace(/\s+/g, ' ');
    var all = employees().filter(function (employee) {
      return employee.payrollNo !== exclude;
    });
    var found = all.filter(function (employee) {
      return matchesQuery(employee, query);
    });

    count.textContent = found.length + ' of ' + all.length + ' employees';

    if (!found.length) {
      list.innerHTML =
        '<p class="count">No employee matches "' + esc(query) + '".</p>';
      return;
    }

    list.innerHTML = found.map(function (employee) {
      var selected = target === 'right'
        ? employee.payrollNo === state.compare
        : employee.payrollNo === state.selected;
      return (
        '<button class="employee" data-action="select" data-target="' +
        target + '" data-payroll="' + esc(employee.payrollNo) +
        '" aria-selected="' + selected + '">' +
        '<span class="num">' + esc(employee.number) + '</span>' +
        '<span class="who"><b>' + esc(employee.name) + '</b><span>Employee no. ' +
        esc(employee.number) + ' · Payroll ' + esc(employee.payrollNo) +
        '</span></span>' + (selected ? icon('check') : '') + '</button>'
      );
    }).join('');
  }

  // ------------------------------------------------------------ events ----

  function removeRoster() {
    if (!window.confirm('Remove the saved roster from this browser?')) return;
    state.roster = null;
    state.selected = null;
    state.compare = null;
    state.error = null;
    state.sheet = null;
    persist();
    render();
  }

  function onDocumentClick(event) {
    var target = event.target;
    var actionEl = target && target.closest ? target.closest('[data-action]') : null;
    if (!actionEl) return;
    var action = actionEl.getAttribute('data-action');

    if (action === 'scrim') {
      // Only close when the backdrop itself was tapped, not the sheet content.
      if (target !== actionEl) return;
      state.sheet = null;
      render();
      return;
    }

    switch (action) {
      case 'import': {
        var input = document.getElementById('file-input');
        if (input) input.click();
        break;
      }
      case 'sample':
        importSample();
        break;
      case 'retry':
        if (state.lastFile) {
          importBytes(state.lastFile.bytes, state.lastFile.name);
        }
        break;
      case 'dismiss':
        state.error = null;
        render();
        break;
      case 'remove':
        removeRoster();
        break;
      case 'search':
        state.sheet = {
          type: 'search',
          target: actionEl.getAttribute('data-target') || 'left'
        };
        state.focusSearch = true;
        render();
        break;
      case 'select':
        selectEmployee(
          actionEl.getAttribute('data-payroll'),
          actionEl.getAttribute('data-target')
        );
        break;
      case 'compare':
        toggleCompare();
        break;
      case 'swap':
        swapComparison();
        break;
      case 'compare-filter':
        state.compareFilter = actionEl.getAttribute('data-filter') || 'all';
        render();
        break;
      case 'compare-day':
        state.sheet = {
          type: 'compare-detail',
          day: parseInt(actionEl.getAttribute('data-day'), 10)
        };
        render();
        break;
      case 'view-grid':
        state.view = 'grid';
        render();
        break;
      case 'view-list':
        state.view = 'list';
        render();
        break;
      case 'day':
        state.sheet = {
          type: 'detail',
          day: parseInt(actionEl.getAttribute('data-day'), 10)
        };
        render();
        break;
    }
  }

  async function onFileChosen(event) {
    var input = event.target;
    var file = input.files && input.files[0];
    input.value = '';
    if (!file) return;
    var buffer = await file.arrayBuffer();
    importBytes(new Uint8Array(buffer), file.name);
  }

  // -------------------------------------------------------- drag & drop ----

  // Counts enter/leave pairs so moving over child elements does not flicker
  // the overlay off and on again.
  var dragDepth = 0;

  function dragHasFiles(dataTransfer) {
    if (!dataTransfer || !dataTransfer.types) return false;
    var types = dataTransfer.types;
    for (var i = 0; i < types.length; i++) {
      if (types[i] === 'Files') return true;
    }
    return false;
  }

  function setDropVisible(visible) {
    var overlay = document.getElementById('drop-overlay');
    if (!overlay) return;
    overlay.classList.toggle('is-visible', visible);
    overlay.setAttribute('aria-hidden', visible ? 'false' : 'true');
  }

  function resetDrag() {
    dragDepth = 0;
    setDropVisible(false);
  }

  function isPdfFile(file) {
    if (!file) return false;
    if (String(file.type || '').toLowerCase() === 'application/pdf') return true;
    return /\.pdf$/i.test(String(file.name || ''));
  }

  // Prefer a PDF when several files are dropped; otherwise keep the first one
  // so its name can be reported back in the error banner.
  function pickDroppedFile(fileList) {
    if (!fileList || !fileList.length) return null;
    for (var i = 0; i < fileList.length; i++) {
      if (isPdfFile(fileList[i])) return fileList[i];
    }
    return fileList[0];
  }

  async function importFile(file) {
    try {
      var buffer = await file.arrayBuffer();
      importBytes(new Uint8Array(buffer), file.name || 'roster.pdf');
    } catch (error) {
      state.error = {
        message: 'Could not read this PDF.',
        details: String((error && error.message) || error)
      };
      render();
    }
  }

  function onDrop(event) {
    event.preventDefault();
    resetDrag();
    var file = pickDroppedFile(event.dataTransfer && event.dataTransfer.files);
    if (!file) return;
    if (!isPdfFile(file)) {
      state.error = {
        message: 'That file is not a PDF.',
        details: 'Dropped "' + (file.name || 'unknown file') +
          '". Drop the monthly roster PDF instead.'
      };
      render();
      return;
    }
    importFile(file);
  }

  function installDragAndDrop() {
    window.addEventListener('dragenter', function (event) {
      if (!dragHasFiles(event.dataTransfer)) return;
      event.preventDefault();
      dragDepth += 1;
      setDropVisible(true);
    });

    window.addEventListener('dragover', function (event) {
      if (!dragHasFiles(event.dataTransfer)) return;
      // Without preventDefault the browser rejects the drop and may open the
      // file in a new tab instead of handing it to the app.
      event.preventDefault();
      if (event.dataTransfer) event.dataTransfer.dropEffect = 'copy';
      if (dragDepth === 0) {
        dragDepth = 1;
        setDropVisible(true);
      }
    });

    window.addEventListener('dragleave', function (event) {
      if (!dragHasFiles(event.dataTransfer)) return;
      dragDepth = Math.max(0, dragDepth - 1);
      if (dragDepth === 0) setDropVisible(false);
    });

    // Dropping anywhere on the page is accepted, not just on the button.
    window.addEventListener('drop', onDrop);

    // Safety nets: the counter can miss an event when the drag exits the
    // window, which would leave the overlay stuck on screen.
    window.addEventListener('dragend', resetDrag);
    window.addEventListener('blur', resetDrag);
  }

  function boot() {
    installWorker();
    restore();
    render();
    installDragAndDrop();

    document.addEventListener('click', onDocumentClick);
    document.addEventListener('input', function (event) {
      if (event.target && event.target.id === 'employee-search') refreshSearch();
    });
    document.addEventListener('change', function (event) {
      if (event.target && event.target.id === 'file-input') onFileChosen(event);
    });
    document.addEventListener('keydown', function (event) {
      if (event.key !== 'Escape') return;
      resetDrag();
      if (state.sheet) {
        state.sheet = null;
        render();
      }
    });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();







