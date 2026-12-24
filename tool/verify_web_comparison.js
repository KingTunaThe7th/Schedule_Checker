/* Headless smoke test for the comparison UI in web_app/app.js.
 *
 * Runs the real app script in a Node VM with a tiny DOM/localStorage stub, so
 * the web mirror of lib/models/employee_comparison.dart is exercised without a
 * browser:
 *
 *   node tool/verify_web_comparison.js
 */
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const appPath = path.join(__dirname, '..', 'web_app', 'app.js');
const code = fs.readFileSync(appPath, 'utf8');

function makeRoster() {
  const shift = (day, raw, kind, start, end) => {
    const value = { day, raw, kind };
    if (start != null) value.start = start;
    if (end != null) value.end = end;
    return value;
  };
  return {
    month: 12,
    year: 2026,
    fileName: 'roster.pdf',
    importedAt: '2026-11-19T12:00:00.000',
    employees: [
      {
        number: '1',
        name: 'Kit Meng',
        payrollNo: '12270',
        shifts: {
          '1': shift(1, '07:30-16:00', 'work', 450, 960),
          '2': shift(2, 'Day Off', 'dayOff'),
          '3': shift(3, '22:00-07:00', 'standby', 1320, 420),
          '4': shift(4, '07:30-16:00', 'work', 450, 960)
        }
      },
      {
        number: '2',
        name: 'Muong Vannak',
        payrollNo: '11897',
        shifts: {
          '1': shift(1, '07:30-16:00', 'work', 450, 960),
          '2': shift(2, 'Day Off', 'dayOff'),
          '3': shift(3, '22:00-07:00', 'standby', 1320, 420),
          '4': shift(4, '08:00-17:00', 'work', 480, 1020)
        }
      }
    ]
  };
}

const storage = {
  'shiftCalendar.roster.v1': JSON.stringify(makeRoster()),
  'shiftCalendar.selectedPayrollNo.v1': '12270',
  'shiftCalendar.comparePayrollNo.v1': '11897'
};

const root = { innerHTML: '' };
const listeners = { document: {}, window: {} };
const document = {
  readyState: 'complete',
  getElementById(id) {
    return id === 'root' ? root : null;
  },
  addEventListener(type, fn) {
    listeners.document[type] = fn;
  }
};
const window = {
  addEventListener(type, fn) {
    listeners.window[type] = fn;
  }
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
  Date,
  Math,
  JSON,
  String,
  Number,
  parseInt,
  isNaN,
  setTimeout: () => 0,
  clearTimeout: () => {}
});

vm.runInContext(code, context);

let failures = 0;
function check(label, condition) {
  if (condition) {
    console.log('  PASS  ' + label);
  } else {
    failures += 1;
    console.log('  FAIL  ' + label);
  }
}

check('compare view renders by default from storage', root.innerHTML.includes('compare-row'));
check('shows both employee names', root.innerHTML.includes('Kit Meng') && root.innerHTML.includes('Muong Vannak'));
check('shows the compare selector label', root.innerHTML.includes('Compare with'));
check('shows the filter chips', root.innerHTML.includes('compare-filter'));
check('identical chip is present', root.innerHTML.includes('identical'));

const countRows = () => (root.innerHTML.match(/data-action="compare-day"/g) || []).length;
check('31 comparison rows', countRows() === 31);

function click(attrs) {
  const actionEl = {
    attrs,
    getAttribute(name) {
      return Object.prototype.hasOwnProperty.call(attrs, name) ? attrs[name] : null;
    }
  };
  listeners.document.click({ target: { closest: () => actionEl } });
}

click({ 'data-action': 'compare-filter', 'data-filter': 'differences' });
check('differences filter keeps only real mismatches', countRows() === 1);

click({ 'data-action': 'compare-filter', 'data-filter': 'matches' });
check('matches filter shows three rows', countRows() === 3);

click({ 'data-action': 'compare-filter', 'data-filter': 'all' });
check('all filter restores 31 rows', countRows() === 31);

click({ 'data-action': 'compare-day', 'data-day': '4' });
check('compare day sheet opens', root.innerHTML.includes('Comparison details'));
check('compare day sheet reports different shifts', root.innerHTML.includes('Different shifts'));

listeners.document.keydown({ key: 'Escape' });
check('escape closes the comparison sheet', !root.innerHTML.includes('Comparison details'));

click({ 'data-action': 'swap' });
check('swap keeps a comparison open', root.innerHTML.includes('compare-row'));

click({ 'data-action': 'compare' });
check('toggle closes the comparison', !root.innerHTML.includes('compare-row'));
check('launch button is back', root.innerHTML.includes('Compare with another employee'));

click({ 'data-action': 'compare' });
check('toggle reopens the comparison', root.innerHTML.includes('compare-row'));

click({ 'data-action': 'select', 'data-target': 'right', 'data-payroll': '11897' });
check(
  'right picker ignores the employee already shown as A',
  storage['shiftCalendar.comparePayrollNo.v1'] === '12270' &&
    storage['shiftCalendar.selectedPayrollNo.v1'] === '11897'
);

click({ 'data-action': 'select', 'data-target': 'left', 'data-payroll': '12270' });
check(
  'picking B as A swaps the two sides',
  storage['shiftCalendar.selectedPayrollNo.v1'] === '12270' &&
    storage['shiftCalendar.comparePayrollNo.v1'] === '11897'
);

if (failures) {
  console.error('\n' + failures + ' WEB COMPARISON CHECK(S) FAILED');
  process.exit(1);
}
console.log('\nALL WEB COMPARISON CHECKS PASSED');
