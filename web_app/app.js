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
      'M17 3h-1V1h-2v2H8V1H6v2H5a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V5a2 2 0 0 0-2-2Zm0 18H5V9h14v12Zm-2-9H7v2h8v-2Zm0 4H7v2h8v-2Z',
    menu: 'M3 6h18v2H3V6Zm0 5h18v2H3v-2Zm0 5h18v2H3v-2Z',
    bus:
      'M4 16c0 .88.39 1.67 1 2.22V20a1 1 0 0 0 1 1h1a1 1 0 0 0 1-1v-1h8v1a1 1 0 0 0 1 1h1a1 1 0 0 0 1-1v-1.78c.61-.55 1-1.34 1-2.22V6c0-3.5-3.58-4-8-4S4 2.5 4 6v10Zm3.5 1a1.5 1.5 0 1 1 0-3 1.5 1.5 0 0 1 0 3Zm9 0a1.5 1.5 0 1 1 0-3 1.5 1.5 0 0 1 0 3ZM6 11V6h12v5H6Z',
    alarm:
      'M22 5.72 17.6 2.2l-1.2 1.6L20.8 7.32 22 5.72ZM7.6 3.8 6.4 2.2 2 5.72l1.2 1.6L7.6 3.8ZM12 4a9 9 0 1 0 0 18 9 9 0 0 0 0-18Zm0 16a7 7 0 1 1 0-14 7 7 0 0 1 0 14Zm1-12h-2v5l4.25 2.52.75-1.23-3-1.79V8Z',
    lock:
      'M18 8h-1V6a5 5 0 0 0-10 0v2H6a2 2 0 0 0-2 2v10a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V10a2 2 0 0 0-2-2ZM9 6a3 3 0 0 1 6 0v2H9V6Zm3 12a2 2 0 1 1 0-4 2 2 0 0 1 0 4Z',
    install: 'M19 9h-4V3H9v6H5l7 7 7-7ZM5 18v2h14v-2H5Z',
    share:
      'M16 5l-1.42 1.42-1.59-1.59V16h-2V4.83L9.42 6.42 8 5l4-4 4 4Zm4 6h-2v7H6v-7H4v7a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-7Z',
    offline:
      'M19.35 10.04A7.49 7.49 0 0 0 12 4C9.11 4 6.6 5.64 5.35 8.04A5.994 5.994 0 0 0 0 14c0 3.31 2.69 6 6 6h13c2.76 0 5-2.24 5-5 0-2.64-2.05-4.78-4.65-4.96ZM10 17l-3.5-3.5 1.41-1.41L10 14.17l5.09-5.08L16.5 10.5 10 17Z'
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
  var STORAGE_SECTION = 'shiftCalendar.section.v1';
  var STORAGE_BUS_ROUTE = 'shiftCalendar.busRoute.v1';
  var STORAGE_ALARMS = 'shiftCalendar.busAlarms.v1';
  var STORAGE_IOS_HINT = 'shiftCalendar.iosInstallHintDismissed.v1';

  // Asia/Phnom_Penh is UTC+7 all year (no daylight saving time).
  var SHUTTLE_TZ_OFFSET_MS = 7 * 60 * 60 * 1000;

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
    lastFile: null,
    page: 'calendar',
    drawerOpen: false,
    busRoute: 'pnhToKti',
    // tripId -> next alarm instant (UTC milliseconds)
    alarms: {},
    alarmBusy: {},
    toast: null,
    focusNav: false,
    installPrompt: null,
    // '' (not applicable) | 'saving' | 'ready' | 'unavailable'
    offlineStatus: ''
  };

  var SHUTTLE = null;
  var TRIP_BY_ID = {};
  var alarmTimers = {};
  var toastTimer = null;
  var midnightTimer = null;
  var swRegistration = null;

  // -------------------------------------------------------- shuttle data ----

  function loadShuttleSchedule() {
    try {
      if (typeof window.shuttleScheduleJson === 'function') {
        var parsed = JSON.parse(window.shuttleScheduleJson());
        if (parsed && parsed.routes && parsed.routes.length) return parsed;
      }
    } catch (e) {
      /* schedule stays unavailable */
    }
    return null;
  }

  function indexShuttle() {
    TRIP_BY_ID = {};
    if (!SHUTTLE) return;
    for (var r = 0; r < SHUTTLE.routes.length; r++) {
      var trips = SHUTTLE.routes[r].trips || [];
      for (var t = 0; t < trips.length; t++) {
        TRIP_BY_ID[trips[t].id] = trips[t];
      }
    }
  }

  function routeById(id) {
    if (!SHUTTLE) return null;
    for (var i = 0; i < SHUTTLE.routes.length; i++) {
      if (SHUTTLE.routes[i].id === id) return SHUTTLE.routes[i];
    }
    return null;
  }

  function tripById(id) {
    return Object.prototype.hasOwnProperty.call(TRIP_BY_ID, id)
      ? TRIP_BY_ID[id]
      : null;
  }

  function activeAlarmCount() {
    var count = 0;
    for (var id in state.alarms) {
      if (Object.prototype.hasOwnProperty.call(state.alarms, id)) count++;
    }
    return count;
  }

  function isIosSafari() {
    if (!window.navigator || !window.navigator.userAgent) return false;
    var ua = String(window.navigator.userAgent);
    var ios =
      /iPad|iPhone|iPod/.test(ua) ||
      (window.navigator.platform === 'MacIntel' &&
        window.navigator.maxTouchPoints > 1);
    if (!ios) return false;
    // Third-party iOS browsers have their own UA tokens; point Safari users to
    // the one-time Home Screen install flow.
    return !/CriOS|FxiOS|EdgiOS|OPiOS|Android/i.test(ua);
  }

  function isStandalone() {
    if (window.navigator && window.navigator.standalone === true) return true;
    try {
      if (
        window.matchMedia &&
        window.matchMedia('(display-mode: standalone)').matches
      ) {
        return true;
      }
    } catch (e) {
      /* fall through */
    }
    return false;
  }

  function iosInstallHint() {
    if (
      !isIosSafari() ||
      isStandalone() ||
      restoreKey(STORAGE_IOS_HINT) === '1'
    ) {
      return '';
    }
    return (
      '<div class="ios-hint" role="note">' +
      '<div class="ios-hint-icon">' + icon('share') + '</div>' +
      '<div class="ios-hint-text">' +
      '<b>Use it in one tap from your Home Screen</b>' +
      '<span>Tap <strong>Share</strong> ' + icon('share') +
      ', then <strong>Add to Home Screen</strong>. The new icon opens ' +
      'full-screen with one tap.</span></div>' +
      '<button class="icon-btn" type="button" data-action="dismiss-ios-hint" ' +
      'aria-label="Dismiss Home Screen tip">' + icon('close') + '</button>' +
      '</div>'
    );
  }

  function initialSection() {
    try {
      var query = (window.location && window.location.search) || '';
      if (query) {
        var match = /[?&]section=(calendar|bus)(?:&|$)/.exec(query);
        if (match) return match[1];
      }
    } catch (e) {
      /* fall through to stored preference */
    }
    return restoreKey(STORAGE_SECTION) === 'bus' ? 'bus' : 'calendar';
  }

  function initialBusRoute() {
    var stored = restoreKey(STORAGE_BUS_ROUTE);
    if (stored && (stored === 'pnhToKti' || stored === 'ktiToPnh')) {
      return stored;
    }
    return 'pnhToKti';
  }

  function phnomPenhParts(ms) {
    var local = new Date(ms + SHUTTLE_TZ_OFFSET_MS);
    return {
      year: local.getUTCFullYear(),
      month: local.getUTCMonth() + 1,
      day: local.getUTCDate(),
      hour: local.getUTCHours(),
      minute: local.getUTCMinutes()
    };
  }

  function phnomPenhUtcMs(year, month, day, hour, minute) {
    return Date.UTC(year, month - 1, day, hour, minute, 0, 0) - SHUTTLE_TZ_OFFSET_MS;
  }

  // Same rule as nextAlarmOccurrence() in lib/models/shuttle_schedule.dart:
  // later today if the alarm time is still ahead, otherwise tomorrow.
  function nextAlarmOccurrence(trip, nowMs) {
    if (!trip || trip.alarmMinutes == null) return null;
    var now = typeof nowMs === 'number' ? nowMs : Date.now();
    var parts = phnomPenhParts(now);
    var hour = Math.floor(trip.alarmMinutes / 60) % 24;
    var minute = ((trip.alarmMinutes % 60) + 60) % 60;
    var candidate = phnomPenhUtcMs(
      parts.year,
      parts.month,
      parts.day,
      hour,
      minute
    );
    if (candidate <= now) {
      candidate = phnomPenhUtcMs(
        parts.year,
        parts.month,
        parts.day + 1,
        hour,
        minute
      );
    }
    return candidate;
  }

  function nextRunLabel(tripId) {
    var at = state.alarms[tripId];
    if (!at) return null;
    var today = phnomPenhParts(Date.now());
    var date = phnomPenhParts(at);
    var todayKey = today.year * 10000 + today.month * 100 + today.day;
    var dateKey = date.year * 10000 + date.month * 100 + date.day;
    var tomorrow = new Date(
      Date.UTC(today.year, today.month - 1, today.day + 1)
    );
    var tomorrowKey =
      tomorrow.getUTCFullYear() * 10000 +
      (tomorrow.getUTCMonth() + 1) * 100 +
      tomorrow.getUTCDate();
    var dayLabel =
      dateKey === todayKey ? 'Today'
      : dateKey === tomorrowKey ? 'Tomorrow'
      : pad2(date.day) + '/' + pad2(date.month);
    return dayLabel + ', ' + pad2(date.hour) + ':' + pad2(date.minute);
  }

  // ---------------------------------------------------------- web alarms ----

  function notificationsSupported() {
    return !!(window.Notification);
  }

  function notificationPermission() {
    if (!notificationsSupported()) return 'unsupported';
    return window.Notification.permission || 'default';
  }

  function requestNotificationPermission() {
    return new Promise(function (resolve) {
      if (!notificationsSupported()) {
        resolve('unsupported');
        return;
      }
      var api = window.Notification;
      if (api.permission === 'granted') {
        resolve('granted');
        return;
      }
      if (api.permission === 'denied') {
        resolve('denied');
        return;
      }
      var settled = false;
      function finish(value) {
        if (settled) return;
        settled = true;
        resolve(value || api.permission || 'denied');
      }
      try {
        var result = api.requestPermission(finish);
        if (result && typeof result.then === 'function') {
          result.then(finish, function () {
            finish(api.permission || 'denied');
          });
        }
      } catch (e) {
        finish(api.permission || 'denied');
      }
    });
  }

  function appIconUrl() {
    try {
      if (window.__SHIFT_CALENDAR_PWA__ && window.location && window.location.href) {
        return new URL('icons/icon-192.png', window.location.href).href;
      }
      if (!document.querySelector) return null;
      var link = document.querySelector('link[rel="icon"]');
      return link && link.href ? link.href : null;
    } catch (e) {
      return null;
    }
  }

  function showSystemNotification(trip) {
    var title = 'Shuttle to KTI in 2 hours';
    var body =
      'Trip ' + trip.number + ' departs ' + trip.departureLabel +
      ' · PNH → KTI';
    var iconUrl = appIconUrl();
    var options = {
      body: body,
      tag: 'shuttle-' + trip.id,
      vibrate: [200, 100, 200],
      data: { tripId: trip.id }
    };
    if (iconUrl) {
      options.icon = iconUrl;
      options.badge = iconUrl;
    }

    function legacyNotification() {
      try {
        var notification = new window.Notification(title, options);
        notification.onclick = function () {
          if (window.focus) window.focus();
          notification.close();
        };
        return true;
      } catch (e) {
        return false;
      }
    }

    if (swRegistration && typeof swRegistration.showNotification === 'function') {
      return swRegistration
        .showNotification(title, options)
        .then(function () {
          return true;
        })
        .catch(function () {
          return legacyNotification();
        });
    }
    return Promise.resolve(legacyNotification());
  }

  function persistAlarms() {
    var payload = {};
    var any = false;
    for (var id in state.alarms) {
      if (!Object.prototype.hasOwnProperty.call(state.alarms, id)) continue;
      payload[id] = state.alarms[id];
      any = true;
    }
    store(STORAGE_ALARMS, any ? JSON.stringify(payload) : null);
  }

  function restoreAlarms() {
    state.alarms = {};
    state.alarmBusy = {};
    var raw = restoreKey(STORAGE_ALARMS);
    if (!raw) return;
    try {
      var data = JSON.parse(raw);
      if (!data || typeof data !== 'object') return;
      var now = Date.now();
      var permission = notificationPermission();
      for (var id in data) {
        if (!Object.prototype.hasOwnProperty.call(data, id)) continue;
        var trip = tripById(id);
        var at = Number(data[id]);
        if (!trip || trip.alarmMinutes == null) continue;
        if (!isFinite(at) || at <= now) continue;
        if (permission !== 'granted') continue;
        state.alarms[id] = at;
      }
    } catch (e) {
      store(STORAGE_ALARMS, null);
    }
  }

  function clearAlarmTimer(tripId) {
    if (alarmTimers[tripId] == null) return;
    clearTimeout(alarmTimers[tripId]);
    delete alarmTimers[tripId];
  }

  function clearAllAlarmTimers() {
    for (var id in alarmTimers) {
      if (Object.prototype.hasOwnProperty.call(alarmTimers, id)) {
        clearTimeout(alarmTimers[id]);
      }
    }
    alarmTimers = {};
  }

  function scheduleAlarmTimer(tripId) {
    clearAlarmTimer(tripId);
    var at = state.alarms[tripId];
    if (!at) return;
    var delay = Math.max(0, at - Date.now());
    // Keep the timeout inside the browser's 32-bit delay limit. The next
    // occurrence is always within 24 hours for current alarm times.
    delay = Math.min(delay, 2147480000);
    alarmTimers[tripId] = setTimeout(function () {
      fireAlarm(tripId);
    }, delay);
  }

  function scheduleAllAlarmTimers() {
    for (var id in state.alarms) {
      if (Object.prototype.hasOwnProperty.call(state.alarms, id)) {
        scheduleAlarmTimer(id);
      }
    }
  }

  function fireAlarm(tripId) {
    if (!Object.prototype.hasOwnProperty.call(state.alarms, tripId)) return;
    delete state.alarms[tripId];
    clearAlarmTimer(tripId);
    persistAlarms();
    var trip = tripById(tripId);
    if (!trip) {
      if (!state.sheet) render();
      return;
    }
    showSystemNotification(trip).then(function (shown) {
      if (!shown) {
        showToast(
          'Bus alarm: Trip ' + trip.number + ' departs ' +
          trip.departureLabel + ' (2 hours from now).'
        );
      }
    });
    if (!state.sheet) render();
  }

  function reconcileAlarms() {
    var due = [];
    var now = Date.now();
    for (var id in state.alarms) {
      if (!Object.prototype.hasOwnProperty.call(state.alarms, id)) continue;
      var at = Number(state.alarms[id]);
      if (!isFinite(at) || at <= now) {
        due.push(id);
      } else if (alarmTimers[id] == null) {
        scheduleAlarmTimer(id);
      }
    }
    for (var i = 0; i < due.length; i++) fireAlarm(due[i]);
  }

  function scheduleMidnightRefresh() {
    if (midnightTimer) clearTimeout(midnightTimer);
    var now = Date.now();
    var parts = phnomPenhParts(now);
    var nextMidnight = phnomPenhUtcMs(
      parts.year,
      parts.month,
      parts.day + 1,
      0,
      0
    );
    var delay = Math.max(1000, nextMidnight - now + 1000);
    midnightTimer = setTimeout(function () {
      scheduleMidnightRefresh();
      reconcileAlarms();
      if (!state.sheet) render();
    }, delay);
  }

  function notificationErrorMessage(permission) {
    if (permission === 'unsupported') {
      return 'Alarms are not available in this browser.';
    }
    return 'Notifications are blocked. Allow notifications for this site, then try again.';
  }

  async function toggleAlarm(tripId, enabled) {
    var trip = tripById(tripId);
    if (!trip || trip.alarmMinutes == null) return;
    if (state.alarmBusy[tripId]) return;
    state.alarmBusy[tripId] = true;
    render();
    try {
      if (!enabled) {
        delete state.alarms[tripId];
        clearAlarmTimer(tripId);
        persistAlarms();
        return;
      }
      var permission = await requestNotificationPermission();
      if (permission !== 'granted') {
        showToast(notificationErrorMessage(permission));
        return;
      }
      var at = nextAlarmOccurrence(trip);
      if (at == null) return;
      state.alarms[tripId] = at;
      persistAlarms();
      scheduleAlarmTimer(tripId);
    } finally {
      delete state.alarmBusy[tripId];
      render();
    }
  }

  function toastHtml() {
    if (!state.toast) return '';
    return (
      '<div class="toast" role="status" aria-live="polite">' +
      esc(state.toast.message) + '</div>'
    );
  }

  function showToast(message) {
    state.toast = { message: message, id: Date.now() };
    if (toastTimer) clearTimeout(toastTimer);
    var id = state.toast.id;
    toastTimer = setTimeout(function () {
      if (!state.toast || state.toast.id !== id) return;
      state.toast = null;
      var el = document.querySelector
        ? document.querySelector('.toast')
        : null;
      if (el && el.parentNode) el.parentNode.removeChild(el);
    }, 5200);
    render();
  }

  function requestPersistentStorage() {
    try {
      if (
        window.navigator &&
        window.navigator.storage &&
        typeof window.navigator.storage.persist === 'function'
      ) {
        var result = window.navigator.storage.persist();
        if (result && typeof result.catch === 'function') {
          result.catch(function () {
            /* best effort: iOS may decline persistent storage */
          });
        }
        return result;
      }
    } catch (e) {
      /* storage persistence is best effort */
    }
    return null;
  }

  function waitForOfflineControl() {
    var sw = window.navigator && window.navigator.serviceWorker;
    if (!sw) return Promise.resolve();
    if (sw.controller) return Promise.resolve();
    if (typeof sw.addEventListener !== 'function') return Promise.resolve();
    return new Promise(function (resolve) {
      var settled = false;
      function finish() {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        if (typeof sw.removeEventListener === 'function') {
          sw.removeEventListener('controllerchange', finish);
        }
        resolve();
      }
      // The first install calls clients.claim(), which fires controllerchange.
      // Wait for it so "Available offline" is only shown once this page is
      // actually controlled by the cache.
      var timer = setTimeout(finish, 4000);
      sw.addEventListener('controllerchange', finish);
    });
  }

  function offlineStatusHtml() {
    if (state.offlineStatus === 'ready') {
      return (
        '<div class="side-offline ready" role="status">' +
        icon('offline') + '<span>Available offline</span></div>'
      );
    }
    if (state.offlineStatus === 'saving') {
      return (
        '<div class="side-offline" role="status">' +
        icon('offline') + '<span>Saving offline copy…</span></div>'
      );
    }
    return '';
  }

  function registerServiceWorker() {
    if (!window.__SHIFT_CALENDAR_PWA__) return;
    requestPersistentStorage();
    if (!window.navigator || !('serviceWorker' in window.navigator)) {
      state.offlineStatus = 'unavailable';
      return;
    }
    var location = window.location;
    if (
      !location ||
      (location.protocol !== 'https:' && location.protocol !== 'http:')
    ) {
      state.offlineStatus = 'unavailable';
      return;
    }
    state.offlineStatus = 'saving';
    render();
    var ready = window.navigator.serviceWorker.register('./sw.js');
    var active = ready.then(function (registration) {
      swRegistration = registration;
      // `ready` resolves once the worker is active and the app shell is
      // precached, so the Home Screen app can then launch without a host.
      if (window.navigator.serviceWorker.ready) {
        return window.navigator.serviceWorker.ready;
      }
      return registration;
    });
    active
      .then(waitForOfflineControl)
      .then(function () {
        state.offlineStatus = 'ready';
        render();
      })
      .catch(function () {
        /* offline cache unavailable; app still works online */
        state.offlineStatus = 'unavailable';
        render();
      });
  }

  function listenForServiceWorkerMessages() {
    if (
      !window.navigator ||
      !window.navigator.serviceWorker ||
      !window.navigator.serviceWorker.addEventListener
    ) {
      return;
    }
    window.navigator.serviceWorker.addEventListener('message', function (event) {
      if (!event.data || event.data.type !== 'open-bus') return;
      state.page = 'bus';
      state.drawerOpen = false;
      state.sheet = null;
      store(STORAGE_SECTION, 'bus');
      render();
    });
  }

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

  function sidebar() {
    var alarmCount = activeAlarmCount();
    var installButton =
      state.installPrompt
        ? '<button class="side-install" data-action="install">' +
          icon('install') + '<span>Install app</span></button>'
        : '';
    return (
      '<aside class="sidebar" id="sidebar" aria-label="Navigation">' +
      '<div class="brand">' +
      '<div class="brand-icon">' + icon('calendar') + '</div>' +
      '<div class="brand-text"><b>Schedule</b><span>Roster &amp; shuttle</span></div>' +
      '</div>' +
      '<div class="nav-heading">SECTIONS</div>' +
      '<nav class="nav-list">' +
      '<button class="nav-item' + (state.page === 'calendar' ? ' active' : '') +
      '" data-action="section" data-section="calendar" aria-current="' +
      (state.page === 'calendar' ? 'page' : 'false') + '">' +
      icon('calendar') + '<span>Shift Calendar</span></button>' +
      '<button class="nav-item' + (state.page === 'bus' ? ' active' : '') +
      '" data-action="section" data-section="bus" aria-current="' +
      (state.page === 'bus' ? 'page' : 'false') + '">' +
      icon('bus') + '<span>Bus Time</span>' +
      (alarmCount > 0
        ? '<span class="nav-badge" aria-label="' + alarmCount +
          ' alarms set">' + alarmCount + '</span>'
        : '') +
      '</button>' +
      '</nav>' +
      '<div class="side-foot">' +
      installButton +
      offlineStatusHtml() +
      '<div class="side-privacy">' + icon('lock') +
      '<span>Data stays on this device</span></div>' +
      '</div></aside>'
    );
  }

  function render() {
    var root = document.getElementById('root');
    var html = '';
    if (state.busy) {
      html += '<div class="progress" role="progressbar" aria-label="Reading PDF"></div>';
    }
    html += '<div class="shell' + (state.drawerOpen ? ' nav-open' : '') + '">';
    html += sidebar();
    if (state.drawerOpen) {
      html += '<button class="nav-scrim" data-action="close-nav" aria-label="Close navigation"></button>';
    }
    html += '<div class="workspace">';
    html += appbar();
    html += '<main class="container">';
    html += iosInstallHint();
    if (state.page === 'bus') {
      html += busView();
    } else {
      if (state.error) html += errorBanner();
      html += state.roster ? rosterView() : emptyState();
    }
    html += '</main></div></div>';
    html += sheetHtml();
    html += toastHtml();
    html += '<input id="file-input" type="file" accept="application/pdf" hidden>';
    root.innerHTML = html;

    if (document.body && document.body.classList) {
      document.body.classList.toggle('nav-open', !!state.drawerOpen);
    }
    if (state.focusNav) {
      state.focusNav = false;
      var activeNav = document.querySelector
        ? document.querySelector('.nav-item.active')
        : null;
      if (activeNav && activeNav.focus) activeNav.focus();
    }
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
    var title = state.page === 'bus' ? 'Bus Time' : 'Shift Calendar';
    var html =
      '<header class="appbar">' +
      '<button class="icon-btn menu-btn" data-action="open-nav" ' +
      'aria-label="Open navigation menu">' + icon('menu') + '</button>' +
      '<h1>' + title + '</h1>';
    if (state.page === 'calendar') {
      var comparing = !!compareEmployee();
      var canCompare = !!(state.roster && state.roster.employees.length > 1);
      if (canCompare) {
        html +=
          '<button class="icon-btn" data-action="compare" aria-label="' +
          (comparing ? 'Exit comparison' : 'Compare two employees') + '"' +
          (state.busy ? ' disabled' : '') + '>' +
          icon(comparing ? 'close' : 'compare') + '</button>';
      }
      html +=
        '<button class="icon-btn" data-action="import" aria-label="Import roster PDF"' +
        (state.busy ? ' disabled' : '') + '>' + icon('upload') + '</button>';
    }
    return html + '</header>';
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
      '<button class="btn text" data-action="section" data-section="bus">' +
      icon('bus') + 'View bus timetable</button>' +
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

  // ----------------------------------------------------------- bus time ----

  function busHeaderCard() {
    var hint = notificationsSupported()
      ? 'Keep this app open for the web alarm to fire.'
      : 'Notifications are not available in this browser.';
    return (
      '<section class="card bus-head">' +
      '<div class="bus-title-row">' +
      '<div class="bus-icon">' + icon('bus') + '</div>' +
      '<div><h2>Company shuttle schedule</h2>' +
      '<p class="meta">Updated ' + esc(SHUTTLE.updatedLabel) +
      ' · Phnom Penh time</p></div></div>' +
      '<div class="bus-notice">' + icon('alarm') +
      '<div><span>Alarms are available on the PNH → KTI side only. Each ' +
      'switch rings once, 2 hours before departure.</span>' +
      '<small>' + esc(hint) + '</small></div></div>' +
      '</section>'
    );
  }

  function tripRow(trip, route) {
    var alarmLabel = trip.alarmLabel;
    var enabled = !!state.alarms[trip.id];
    var busy = !!state.alarmBusy[trip.id];
    var nextRun = enabled ? nextRunLabel(trip.id) : null;
    var html =
      '<div class="trip-row" data-trip="' + esc(trip.id) + '">' +
      '<span class="trip-num">' + trip.number + '</span>' +
      '<div class="trip-times">' +
      '<div class="time-block"><span class="time-label">Departs</span>' +
      '<strong>' + esc(trip.departureLabel) + '</strong></div>' +
      '<span class="trip-arrow" aria-hidden="true">→</span>' +
      '<div class="time-block"><span class="time-label">Arrives</span>' +
      '<strong>' + esc(trip.arrivalLabel) + '</strong></div>' +
      '</div>';
    if (alarmLabel != null) {
      html +=
        '<div class="trip-alarm">' +
        '<div class="alarm-text">' +
        '<span class="alarm-label' + (enabled ? ' on' : '') + '">Alarm ' +
        esc(alarmLabel) + '</span>' +
        '<span class="alarm-sub">' +
        esc(enabled && nextRun != null ? nextRun : '2h before') +
        '</span></div>' +
        '<button class="switch" type="button" role="switch" aria-checked="' +
        (enabled ? 'true' : 'false') + '" aria-label="Alarm for ' +
        esc(trip.departureLabel) + ' departure from PNH to KTI" ' +
        'data-action="alarm" data-trip="' + esc(trip.id) + '"' +
        (busy ? ' disabled' : '') + '></button>' +
        '</div>';
    }
    return html + '</div>';
  }

  function busView() {
    if (!SHUTTLE) {
      return (
        '<section class="card"><div class="roster-head">' + icon('bus') +
        '<h2>Bus Time</h2></div>' +
        '<p class="meta">The shuttle schedule could not be loaded. ' +
        'Rebuild the web app to include it.</p></section>'
      );
    }
    var route = routeById(state.busRoute) || SHUTTLE.routes[0];
    var trips = route.trips || [];
    var activeCount = activeAlarmCount();
    var html = busHeaderCard();
    html +=
      '<div class="route-tabs" role="group" aria-label="Shuttle route">';
    for (var r = 0; r < SHUTTLE.routes.length; r++) {
      var candidate = SHUTTLE.routes[r];
      html +=
        '<button class="route-tab" type="button" data-action="bus-route" ' +
        'data-route="' + esc(candidate.id) + '" aria-pressed="' +
        (candidate.id === route.id) + '">' + esc(candidate.label) + '</button>';
    }
    html += '</div>';
    html +=
      '<section class="route-card" aria-label="' + esc(route.label) + '">' +
      '<div class="route-header"><div><h2>' + esc(route.label) + '</h2>' +
      '<p>' + esc(route.pdfLabel + ' · ' + trips.length + ' trips') + '</p>' +
      '</div>' +
      (route.supportsAlarm && activeCount > 0
        ? '<span class="alarm-badge">' + activeCount + ' alarm' +
          (activeCount === 1 ? '' : 's') + ' set</span>'
        : '') +
      '</div><div class="trip-list">';
    for (var i = 0; i < trips.length; i++) {
      html += tripRow(trips[i], route);
    }
    return html + '</div></section>';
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
      case 'open-nav':
        state.drawerOpen = true;
        state.focusNav = true;
        render();
        break;
      case 'close-nav':
        state.drawerOpen = false;
        render();
        break;
      case 'dismiss-ios-hint':
        store(STORAGE_IOS_HINT, '1');
        render();
        break;
      case 'section': {
        var section = actionEl.getAttribute('data-section');
        if (section !== 'calendar' && section !== 'bus') break;
        state.page = section;
        state.drawerOpen = false;
        state.sheet = null;
        store(STORAGE_SECTION, section);
        render();
        if (window.scrollTo) window.scrollTo(0, 0);
        break;
      }
      case 'bus-route': {
        var routeId = actionEl.getAttribute('data-route');
        if (!routeId) break;
        state.busRoute = routeId;
        store(STORAGE_BUS_ROUTE, routeId);
        render();
        break;
      }
      case 'alarm': {
        var tripId = actionEl.getAttribute('data-trip');
        if (tripId) {
          toggleAlarm(tripId, !state.alarms[tripId]);
        }
        break;
      }
      case 'install': {
        if (!state.installPrompt) break;
        var promptEvent = state.installPrompt;
        state.installPrompt = null;
        try {
          promptEvent.prompt();
        } catch (e) {
          /* the browser withdrew the install prompt */
        }
        render();
        break;
      }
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
    SHUTTLE = loadShuttleSchedule();
    indexShuttle();
    if (isStandalone() && document.documentElement &&
        document.documentElement.classList) {
      document.documentElement.classList.add('standalone');
    }
    installWorker();
    restore();
    restoreAlarms();
    state.page = initialSection();
    state.busRoute = initialBusRoute();
    scheduleAllAlarmTimers();
    scheduleMidnightRefresh();
    render();
    installDragAndDrop();
    registerServiceWorker();
    listenForServiceWorkerMessages();

    document.addEventListener('click', onDocumentClick);
    document.addEventListener('input', function (event) {
      if (event.target && event.target.id === 'employee-search') refreshSearch();
    });
    document.addEventListener('change', function (event) {
      if (event.target && event.target.id === 'file-input') onFileChosen(event);
    });
    document.addEventListener('visibilitychange', function () {
      if (document.visibilityState === 'visible') reconcileAlarms();
    });
    document.addEventListener('keydown', function (event) {
      if (event.key !== 'Escape') return;
      resetDrag();
      if (state.drawerOpen) {
        state.drawerOpen = false;
        render();
        return;
      }
      if (state.sheet) {
        state.sheet = null;
        render();
      }
    });

    window.addEventListener('focus', function () {
      reconcileAlarms();
    });
    window.addEventListener('beforeinstallprompt', function (event) {
      event.preventDefault();
      state.installPrompt = event;
      render();
    });
    window.addEventListener('appinstalled', function () {
      state.installPrompt = null;
      render();
    });
    if (window.matchMedia) {
      var desktop = window.matchMedia('(min-width: 840px)');
      var onDesktopChange = function (event) {
        if (event.matches && state.drawerOpen) {
          state.drawerOpen = false;
          render();
        }
      };
      if (desktop.addEventListener) desktop.addEventListener('change', onDesktopChange);
      else if (desktop.addListener) desktop.addListener(onDesktopChange);
    }
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();







