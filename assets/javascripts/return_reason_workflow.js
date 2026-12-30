(function () {
  'use strict';

  const markerSelector = '[data-tj-return-reason]';
  const states = new WeakMap();

  function controls(marker) {
    const form = marker.form;
    const name = 'issue[custom_field_values][' + marker.dataset.reasonFieldId + ']';
    return Array.from(form.querySelectorAll('[name="' + name + '"]'));
  }

  function valueOf(fields) {
    const radio = fields.find(field => field.type === 'radio');
    if (radio) return (fields.find(field => field.checked) || {}).value || '';
    return fields[0] ? fields[0].value : '';
  }

  function setValue(fields, value) {
    fields.forEach(field => {
      if (field.type === 'radio') {
        field.checked = value !== '' && field.value === value;
      } else if (field.tagName === 'SELECT') {
        // Native required list fields may omit a blank choice.
        if (value === '' && !Array.from(field.options).some(option => option.value === '')) {
          const option = document.createElement('option');
          option.value = '';
          option.textContent = 'Select a Return Reason';
          field.add(option, 0);
        }
        field.value = value;
        if (field.selectedIndex < 0) field.value = '';
      } else {
        field.value = value;
      }
    });
  }

  function sync(marker) {
    if (!marker.form) return;
    const status = marker.form.querySelector('#issue_status_id');
    if (!status) return;
    const returned = marker.dataset.returnedStatusIds.split(',').includes(status.value);
    const active = returned && status.value !== marker.dataset.originalStatusId;
    const fields = controls(marker);
    let state = states.get(marker);
    if (!state) {
      state = { active: false, fields: [], confirmed: '', required: new WeakMap() };
      states.set(marker, state);
    }

    const replaced = fields.length !== state.fields.length || fields.some((field, i) => field !== state.fields[i]);
    if (active) {
      if (!state.active) state.confirmed = '';
      if (!state.active || replaced) {
        setValue(fields, state.confirmed);
        if (fields.length && valueOf(fields) !== state.confirmed) state.confirmed = '';
      }
      fields.forEach(field => {
        if (!state.required.has(field)) state.required.set(field, field.required);
        field.required = true;
      });
      marker.value = state.confirmed;
    } else if (state.active) {
      // Cancelled transition: restore the previous visible value rather than
      // inadvertently clearing CF 66 on an unrelated edit.
      setValue(fields, marker.dataset.originalReason || '');
      fields.forEach(field => { if (state.required.has(field)) field.required = state.required.get(field); });
      state.confirmed = '';
      marker.value = '';
    }
    state.active = active;
    state.fields = fields;
  }

  function syncAll() {
    document.querySelectorAll(markerSelector).forEach(sync);
  }

  function changed(event) {
    const marker = event.target.form && event.target.form.querySelector(markerSelector);
    if (!marker) return;
    if (event.target.id === 'issue_status_id') {
      // Capture before Redmine serializes the form for its AJAX status update.
      sync(marker);
      return;
    }
    const state = states.get(marker);
    const fields = controls(marker);
    if (state && state.active && fields.includes(event.target)) {
      state.confirmed = valueOf(fields);
      marker.value = state.confirmed;
    }
  }

  function initialize() {
    syncAll();
    document.addEventListener('change', changed, true);
    document.addEventListener('input', changed, true);
    new MutationObserver(syncAll).observe(document.body, { childList: true, subtree: true });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', initialize);
  else initialize();
})();
