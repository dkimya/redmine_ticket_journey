const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const test = require('node:test');
const source = fs.readFileSync(require('node:path').join(__dirname, '../../assets/javascripts/return_reason_workflow.js'), 'utf8');

function mockPage({ originalStatus = '1', statusValue = originalStatus, hasField = true } = {}) {
  const handlers = {};
  let observer;
  const status = { id: 'issue_status_id', value: statusValue };
  const marker = { value: '', dataset: { reasonFieldId: '66', originalStatusId: originalStatus,
    returnedStatusIds: '2', originalReason: 'False QA Pass' } };
  const form = { querySelector: selector => selector === '#issue_status_id' ? status : marker,
    querySelectorAll: () => fields };
  status.form = marker.form = form;
  function select(value = 'False QA Pass') {
    const field = { tagName: 'SELECT', type: 'select-one', required: false, form,
      options: [{ value: 'False QA Pass' }, { value: 'Wrong Implementation' }],
      add(option, index) { this.options.splice(index, 0, option); } };
    let current = value;
    Object.defineProperty(field, 'value', { get: () => current, set: next => {
      current = field.options.some(option => option.value === next) ? next : '';
    } });
    Object.defineProperty(field, 'selectedIndex', { get: () => field.options.findIndex(option => option.value === current) });
    return field;
  }
  let fields = hasField ? [select()] : [];
  vm.runInNewContext(source, { document: { readyState: 'complete', body: {},
    querySelectorAll: () => [marker], createElement: () => ({}),
    addEventListener(name, callback, capture) { assert.equal(capture, true); handlers[name] = callback; } },
    MutationObserver: class { constructor(callback) { observer = callback; } observe() {} } });
  return { marker, get field() { return fields[0]; },
    changeStatus(value) { status.value = value; handlers.change({ target: status }); },
    choose(value) { fields[0].value = value; handlers.change({ target: fields[0] }); },
    replaceField(value) { fields = [select(value)]; observer(); },
    removeField() { fields = []; observer(); } };
}

test('entering Returned clears the old value and requires explicit selection, even of the same reason', () => {
  const page = mockPage();
  page.changeStatus('2');
  assert.equal(page.field.value, '');
  assert.equal(page.field.required, true);
  assert.equal(page.marker.value, '');
  page.choose('False QA Pass');
  assert.equal(page.marker.value, 'False QA Pass');
});

test('AJAX replacement clears a previously populated value until the user selects a reason', () => {
  const page = mockPage({ hasField: false });
  page.changeStatus('2');
  page.replaceField('False QA Pass');
  assert.equal(page.field.value, '');
  page.choose('Wrong Implementation');
  page.removeField();
  page.replaceField('False QA Pass');
  assert.equal(page.field.value, 'Wrong Implementation');
  assert.equal(page.marker.value, 'Wrong Implementation');
});

test('cancelled return restores the previous value and a new attempt requires fresh selection', () => {
  const page = mockPage();
  page.changeStatus('2');
  page.choose('Wrong Implementation');
  page.changeStatus('1');
  assert.equal(page.field.value, 'False QA Pass');
  assert.equal(page.field.required, false);
  assert.equal(page.marker.value, '');
  page.changeStatus('2');
  assert.equal(page.field.value, '');
});

test('ordinary edits to an already Returned ticket leave the saved reason untouched', () => {
  const page = mockPage({ originalStatus: '2' });
  assert.equal(page.field.value, 'False QA Pass');
  assert.equal(page.field.required, false);
  page.changeStatus('1');
  assert.equal(page.field.value, 'False QA Pass');
});
