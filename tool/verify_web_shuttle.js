/* Headless smoke test for the web Bus Time screen and navigation side panel.
 *
 * Loads the real compiled Dart shuttle schedule (build/web_app/parser.js) and
 * runs web_app/app.js in a Node VM with a stubbed DOM, localStorage, clock and
 * Notification API:
 *
 *   python3 tools/build_single_file.py
 *   node tool/verify_web_shuttle.js
 */
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const rootDir = path.join(__dirname, '..');
const parserPath = path.join(rootDir, 'build', 'web_app', 'parser.js');
const appPath = path.join(rootDir, 'web_app', 'app.js');
if (!fs.existsSync(parserPath)) {
  console.error('Missing build/web_app/parser.js — run tools/build_single_file.py first.');
  process.exit(1);
}

// Pull the shuttle timetable out of the compiled Dart bridge.
const bridge = {};
const parserContext = vm.createContext({
  self: bridge,
  window: bridge,
  console
});
vm.runInContext(fs.readFileSync(parserPath, 'utf8'), parserContext);
const scheduleJson = bridge.shuttleScheduleJson();
const schedule = JSON.parse(scheduleJson);

const appCode = fs.readFileSync(appPath, 'utf8');
const RealDate = Date;
let fakeNow = RealDate.UTC(2026, 11, 24, 7, 0, 0); // 14:00 in Phnom Penh
class FakeDate extends RealDate {
  constructor(...args) {
    if (args.length === 0) super(fakeNow);
    else super(...args);
  }
  static now() {
    return fakeNow;
  }
}

let nextTimerId = 1;
const timers = new Map();
function fakeSetTimeout(fn, delay) {
  const id = nextTimerId++;
  timers.set(id, { fn, due: fakeNow + Math.max(0, Number(delay) || 0) });
  return id;
}
function fakeClearTimeout(id) {
  timers.delete(id);
}
function runDueTimers() {
  let ran = true;
  while (ran) {
    ran = false;
    for (const [id, timer] of Array.from(timers.entries())) {
      if (timer.due <= fakeNow) {
        timers.delete(id);
        timer.fn();
        ran = true;
        break;
      }
    }
  }
}

function makeHarness(options = {}) {
  const storage = Object.assign(
    { 'shiftCalendar.section.v1': 'bus' },
    options.storage || {}
  );
  const root = { innerHTML: '' };
  const listeners = { document: {}, window: {} };
  const notifications = [];
  const bodyClasses = new Set();
  const body = {
    classList: {
      toggle(name, force) {
        if (force) bodyClasses.add(name);
        else bodyClasses.delete(name);
      }
    }
  };
  const document = {
    readyState: 'complete',
    body,
    visibilityState: 'visible',
    getElementById(id) {
      return id === 'root' ? root : null;
    },
    querySelector() {
      return null;
    },
    addEventListener(type, fn) {
      listeners.document[type] = fn;
    }
  };

  class FakeNotification {
    constructor(title, opts) {
      notifications.push({ title, options: opts });
      this.close = () => {};
    }
  }
  if (options.notifications !== false) {
    FakeNotification.permission = options.permission || 'default';
    FakeNotification.requestPermission = function (callback) {
      FakeNotification.permission = options.grantOnRequest === false ? 'denied' : 'granted';
      const result = FakeNotification.permission;
      if (callback) callback(result);
      return Promise.resolve(result);
    };
  }

  var persisted = 0;
  var navigator = undefined;
  if (options.ios || options.offline) {
    navigator = {
      userAgent:
        options.ios === 'chrome'
          ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) CriOS/130.0.0.0 Mobile/15E148 Safari/604.1'
          : options.ios
            ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1'
            : 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/130.0.0.0 Safari/537.36',
      standalone: !!options.standalone,
      maxTouchPoints: options.ios ? 5 : 0
    };
    if (options.offline) {
      navigator.storage = {
        persist() {
          persisted += 1;
          return Promise.resolve(true);
        }
      };
      navigator.serviceWorker = {
        controller: {},
        register() {
          return options.offline === 'fail'
            ? Promise.reject(new Error('offline cache unavailable'))
            : Promise.resolve({ scope: 'https://example.test/' });
        },
        ready: Promise.resolve({ scope: 'https://example.test/' })
      };
    }
  }
  const window = {
    location: { search: options.search || '', protocol: 'https:', href: 'https://example.test/' },
    Notification: options.notifications === false ? undefined : FakeNotification,
    navigator,
    __SHIFT_CALENDAR_PWA__: !!options.pwa,
    addEventListener(type, fn) {
      listeners.window[type] = fn;
    },
    scrollTo() {},
    matchMedia: null,
    focus() {}
  };
  const localStorage = {
    getItem(key) {
      return Object.prototype.hasOwnProperty.call(storage, key) ? storage[key] : null;
    },
    setItem(key, value) {
      storage[key] = String(value);
    },
    removeItem(key) {
      delete storage[key];
    }
  };

  const context = vm.createContext({
    document,
    window,
    localStorage,
    console,
    URL,
    Blob,
    atob,
    Date: FakeDate,
    Math,
    JSON,
    String,
    Number,
    parseInt,
    isNaN,
    Promise,
    setTimeout: fakeSetTimeout,
    clearTimeout: fakeClearTimeout
  });
  window.shuttleScheduleJson = () => scheduleJson;
  vm.runInContext(appCode, context);

  function click(attrs) {
    const actionEl = {
      getAttribute(name) {
        return Object.prototype.hasOwnProperty.call(attrs, name) ? attrs[name] : null;
      }
    };
    listeners.document.click({
      target: { closest: () => actionEl }
    });
  }

  return {
    root,
    storage,
    notifications,
    bodyClasses,
    listeners,
    click,
    FakeNotification,
    get persisted() {
      return persisted;
    }
  };
}

const wait = () => new Promise((resolve) => setImmediate(resolve));

let failures = 0;
function check(label, condition) {
  if (condition) {
    console.log('  PASS  ' + label);
  } else {
    failures += 1;
    console.log('  FAIL  ' + label);
  }
}
function count(html, needle) {
  return (html.split(needle).length - 1);
}

(async () => {
  console.log('Web shuttle schedule / navigation checks');
  check('Dart bridge exposes 2 shuttle routes', schedule.routes.length === 2);
  check(
    'schedule has 21 PNH -> KTI trips and 25 KTI -> PNH trips',
    schedule.routes[0].trips.length === 21 && schedule.routes[1].trips.length === 25
  );
  check('schedule update date is 09 October 2025', schedule.updatedLabel === '09 October 2025');

  const h = makeHarness();
  let html = h.root.innerHTML;

  check('Bus Time opens without a roster', html.includes('Company shuttle schedule') && !html.includes('No roster yet'));
  check('shows the PDF update date and Phnom Penh time', html.includes('Updated 09 October 2025 · Phnom Penh time'));
  check('sidebar lists Shift Calendar and Bus Time', html.includes('Shift Calendar') && html.includes('Bus Time'));
  check('Bus Time is the active section', /class="nav-item active"[^>]*data-section="bus"/.test(html));
  check('PNH -> KTI has 21 trips', html.includes('PPIA → TIA · 21 trips'));
  check('PNH -> KTI renders 21 alarm switches', count(html, 'role="switch"') === 21);
  check('each alarm is 2h before departure', html.includes('Alarm 01:30') && html.includes('Alarm 19:00') && html.includes('2h before'));

  // Switch to KTI -> PNH.
  h.click({ 'data-action': 'bus-route', 'data-route': 'ktiToPnh' });
  html = h.root.innerHTML;
  check('KTI -> PNH route switch works', html.includes('TIA → PPIA · 25 trips'));
  check('KTI -> PNH has no alarm switches', count(html, 'role="switch"') === 0);
  check('KTI -> PNH has 25 trip rows', count(html, 'class="trip-row"') === 25);
  check('route choice is persisted', h.storage['shiftCalendar.busRoute.v1'] === 'ktiToPnh');
  h.click({ 'data-action': 'bus-route', 'data-route': 'pnhToKti' });

  // Enable the first alarm; permission starts as "default".
  h.click({ 'data-action': 'alarm', 'data-trip': 'pnh-kti-01' });
  await wait();
  await wait();
  html = h.root.innerHTML;
  check('notification permission is requested on first toggle', h.FakeNotification.permission === 'granted');
  check(
    'alarm is scheduled for the next occurrence (tomorrow 01:30)',
    html.includes('Tomorrow, 01:30')
  );
  check('enabled switch is checked', /role="switch" aria-checked="true"[^>]*data-trip="pnh-kti-01"/.test(html));
  check('header shows 1 alarm set', html.includes('1 alarm set'));
  check('sidebar badge shows 1', /class="nav-badge"[^>]*>1</.test(html));
  const savedAlarms = JSON.parse(h.storage['shiftCalendar.busAlarms.v1']);
  const alarmAt = savedAlarms['pnh-kti-01'];
  check(
    'alarm timestamp is 2026-12-24 18:30 UTC (01:30 Phnom Penh)',
    alarmAt === RealDate.UTC(2026, 11, 24, 18, 30, 0)
  );

  // Move the fake clock to the alarm instant and let the timer fire.
  fakeNow = alarmAt;
  runDueTimers();
  await wait();
  await wait();
  html = h.root.innerHTML;
  check(
    'alarm fires a notification 2 hours before departure',
    h.notifications.length === 1 &&
      h.notifications[0].title === 'Shuttle to KTI in 2 hours' &&
      h.notifications[0].options.body.includes('03:30')
  );
  check('alarm is one-shot and clears after firing', !h.storage['shiftCalendar.busAlarms.v1']);
  check('switch returns to off after firing', /role="switch" aria-checked="false"[^>]*data-trip="pnh-kti-01"/.test(html));

  // Denied permission path.
  const denied = makeHarness({ permission: 'denied' });
  denied.click({ 'data-action': 'alarm', 'data-trip': 'pnh-kti-02' });
  await wait();
  await wait();
  check(
    'denied notifications show a clear error and keep the switch off',
    denied.root.innerHTML.includes('Notifications are blocked') &&
      !denied.storage['shiftCalendar.busAlarms.v1']
  );

  // Browser without Notification support.
  const unsupported = makeHarness({ notifications: false });
  unsupported.click({ 'data-action': 'alarm', 'data-trip': 'pnh-kti-01' });
  await wait();
  await wait();
  check(
    'unsupported browsers show an unavailable message',
    unsupported.root.innerHTML.includes('Alarms are not available in this browser')
  );

  // Drawer + section navigation and no-roster calendar view.
  const nav = makeHarness({ storage: { 'shiftCalendar.section.v1': 'bus' } });
  nav.click({ 'data-action': 'open-nav' });
  check('menu button opens the navigation drawer', /class="shell nav-open"/.test(nav.root.innerHTML));
  check('drawer scrim is rendered while open', nav.root.innerHTML.includes('data-action="close-nav"'));
  nav.click({ 'data-action': 'close-nav' });
  check('scrim closes the drawer', !/class="shell nav-open"/.test(nav.root.innerHTML));
  nav.click({ 'data-action': 'section', 'data-section': 'calendar' });
  check(
    'sidebar navigates back to Shift Calendar',
    nav.root.innerHTML.includes('No roster yet') && nav.root.innerHTML.includes('View bus timetable')
  );
  nav.click({ 'data-action': 'section', 'data-section': 'bus' });
  check('sidebar navigates to Bus Time', nav.root.innerHTML.includes('Company shuttle schedule'));
  check('section choice is persisted', nav.storage['shiftCalendar.section.v1'] === 'bus');

  // PWA shortcut URL (?section=bus) overrides storage.
  const shortcut = makeHarness({
    search: '?section=bus',
    storage: { 'shiftCalendar.section.v1': 'calendar' }
  });
  check('?section=bus opens Bus Time directly', shortcut.root.innerHTML.includes('Company shuttle schedule'));

  // iPhone Safari shows the one-time Home Screen install hint once.
  const ios = makeHarness({ ios: 'safari' });
  check(
    'iPhone Safari shows the one-tap Home Screen tip',
    ios.root.innerHTML.includes('Use it in one tap from your Home Screen') &&
      ios.root.innerHTML.includes('Add to Home Screen')
  );
  ios.click({ 'data-action': 'dismiss-ios-hint' });
  check(
    'the Home Screen tip can be dismissed and stays dismissed',
    ios.storage['shiftCalendar.iosInstallHintDismissed.v1'] === '1' &&
      !ios.root.innerHTML.includes('Use it in one tap from your Home Screen')
  );
  const standalone = makeHarness({ ios: 'safari', standalone: true });
  check(
    'installed Home Screen app hides the install tip',
    !standalone.root.innerHTML.includes('Use it in one tap from your Home Screen')
  );
  const iosChrome = makeHarness({ ios: 'chrome' });
  check(
    'non-Safari iOS browsers do not show the Safari tip',
    !iosChrome.root.innerHTML.includes('Use it in one tap from your Home Screen')
  );

  // Deployed PWA: asks for persistent storage and reports when the offline
  // copy has finished saving.
  const pwa = makeHarness({ pwa: true, offline: true });
  check(
    'PWA shows that the offline copy is being saved',
    pwa.root.innerHTML.includes('Saving offline copy')
  );
  await wait();
  await wait();
  check(
    'PWA becomes available offline after the service worker is ready',
    pwa.root.innerHTML.includes('Available offline') &&
      !pwa.root.innerHTML.includes('Saving offline copy')
  );
  check('PWA requests persistent browser storage', pwa.persisted === 1);
  const pwaFailed = makeHarness({ pwa: true, offline: 'fail' });
  await wait();
  await wait();
  check(
    'failed offline caching hides the status without breaking the app',
    !pwaFailed.root.innerHTML.includes('Saving offline copy') &&
      !pwaFailed.root.innerHTML.includes('Available offline') &&
      pwaFailed.root.innerHTML.includes('Company shuttle schedule')
  );

  if (failures) {
    console.error('\n' + failures + ' WEB SHUTTLE CHECK(S) FAILED');
    process.exit(1);
  }
  console.log('\nALL WEB SHUTTLE CHECKS PASSED');
})();
