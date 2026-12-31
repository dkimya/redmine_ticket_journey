const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const test = require('node:test');
const source = fs.readFileSync(require('node:path').join(__dirname, '../../assets/javascripts/developer_award_apply.js'), 'utf8');

function enhance({ value = '2026-11', ids = ['12', '34'], withForm = true, policy = 'V01HA' } = {}) {
  const handlers = {}, formHandlers = {}, pageHandlers = {}, navigations = [];
  const path = '/redmine/projects/example/performance/developer_of_the_month';
  const month = { value, getAttribute: () => '2026-11', focus() { this.focused = true; } };
  const roster = { options: ids.map(value => ({ value, selected: true, disabled: false })), focus() { this.focused = true; } };
  roster.options.push({ value: '99', selected: false });
  const button = { type: 'submit', disabled: false, dataset: { developerAwardUrl: path },
    addEventListener: (name, callback) => { handlers[name] = callback; },
    form: withForm ? { addEventListener: (name, callback) => { formHandlers[name] = callback; } } : null };
  const status = { textContent: '', dataset: { reportRefreshStatus: 'Calculating report. Please wait.' } };
  const error = { textContent: '', hidden: true };
  const trigger = { focus() { this.focused = true; } };
  const controls = { '[data-developer-award-url]': button, '[data-developer-award-month]': month,
    '[data-developer-award-roster]': roster, '[data-developer-award-policy]': { value: policy }, '[data-report-refresh-status]': status,
    '[data-developer-award-error]': error, '#owner_id-trigger': trigger };
  vm.runInNewContext(source, { URL, Array, document: { readyState: 'complete', querySelector: () => ({ querySelector: key => controls[key] }) },
    window: { location: { href: 'https://redmine.example.test' + path, assign: url => navigations.push(url) },
      addEventListener: (name, callback) => { pageHandlers[name] = callback; } } });
  function dispatch(handler) {
    const event = { defaultPrevented: false, preventDefault() { this.defaultPrevented = true; } };
    handler(event);
    return event;
  }
  return { button, month, roster, status, error, trigger, path, navigations,
    click: () => dispatch(handlers.click), submit: () => dispatch(formHandlers.submit), restore: pageHandlers.pageshow };
}

test('Apply directly navigates with the month and all fifteen selected IDs, even without a native form', () => {
  const ids = Array.from({ length: 15 }, (_, i) => String(i + 1));
  const page = enhance({ ids, withForm: false });
  assert.equal(page.button.type, 'button');
  assert.equal(page.click().defaultPrevented, true);
  assert.equal(page.navigations.length, 1);
  const url = new URL(page.navigations[0]);
  assert.equal(url.pathname, page.path);
  assert.equal(url.searchParams.get('month'), '2026-11');
  assert.deepEqual(url.searchParams.getAll('owner_ids[]'), ids);
  assert.equal(page.button.disabled, true);
  assert.match(page.status.textContent, /Calculating/);
  page.click();
  assert.equal(page.navigations.length, 1);
  page.restore();
  assert.equal(page.button.disabled, false);
  assert.equal(page.status.textContent, '');
});

test('a valid keyboard form submit uses the same URL construction', () => {
  const page = enhance();
  assert.equal(page.submit().defaultPrevented, true);
  assert.deepEqual(new URL(page.navigations[0]).searchParams.getAll('owner_ids[]'), ['12', '34']);
});

test('V10HA preview selection survives enhanced Apply', () => {
  const page = enhance({ policy: 'V10HA' });
  page.click();
  assert.equal(new URL(page.navigations[0]).searchParams.get('policy'), 'V10HA');
});

test('invalid and future month values produce visible validation instead of silent failure', () => {
  for (const value of ['2026-12', '2026-13', 'November 2026', '']) {
    const page = enhance({ value });
    page.click();
    assert.equal(page.navigations.length, 0);
    assert.equal(page.error.hidden, false);
    assert.match(page.error.textContent, /completed reporting month/);
    assert.equal(page.month.focused, true);
  }
});

test('missing roster produces a visible validation error and a changed selection is submitted', () => {
  const page = enhance({ ids: [] });
  page.click();
  assert.equal(page.navigations.length, 0);
  assert.equal(page.error.hidden, false);
  assert.equal(page.trigger.focused, true);
  page.roster.options[0].selected = true;
  page.click();
  assert.equal(page.error.hidden, true);
  assert.deepEqual(new URL(page.navigations[0]).searchParams.getAll('owner_ids[]'), ['99']);
});
