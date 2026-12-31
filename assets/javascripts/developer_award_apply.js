(function () {
  'use strict';

  function initialize() {
    var page = document.querySelector('.developer-award-page');
    if (!page) return;
    var apply = page.querySelector('[data-developer-award-url]');
    var month = page.querySelector('[data-developer-award-month]');
    var roster = page.querySelector('[data-developer-award-roster]');
    var policy = page.querySelector('[data-developer-award-policy]');
    var status = page.querySelector('[data-report-refresh-status]');
    var error = page.querySelector('[data-developer-award-error]');
    if (!apply || !month || !roster || !status || !error || apply.dataset.awardEnhanced) return;
    apply.dataset.awardEnhanced = 'true';
    var navigating = false;

    function reset() {
      navigating = false;
      apply.disabled = false;
      status.textContent = '';
      error.textContent = '';
      error.hidden = true;
    }

    function showError(message, control) {
      error.textContent = message;
      error.hidden = false;
      if (control) control.focus();
    }

    function navigate(event) {
      event.preventDefault();
      if (navigating) return;
      reset();
      var value = month.value.trim();
      var max = month.getAttribute('max');
      if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(value) || (max && value > max)) {
        showError('Choose a completed reporting month (YYYY-MM).', month);
        return;
      }
      // The shared picker updates the underlying native options. Do not depend
      // on the browser serializing the hidden multiple select or on host form
      // submit handlers (including those supplied by other plugins).
      var owners = Array.from(roster.options).filter(function (option) {
        return option.selected && !option.disabled;
      }).map(function (option) { return option.value; });
      if (!owners.length || owners.some(function (id) { return !/^[1-9]\d*$/.test(id); })) {
        showError('Select at least one developer from the roster.', page.querySelector('#owner_id-trigger') || roster);
        return;
      }
      var url = new URL(apply.dataset.developerAwardUrl, window.location.href);
      url.searchParams.set('month', value);
      if (policy) url.searchParams.set('policy', policy.value);
      url.searchParams.delete('owner_ids[]');
      owners.forEach(function (id) { url.searchParams.append('owner_ids[]', id); });
      navigating = true;
      apply.disabled = true;
      status.textContent = status.dataset.reportRefreshStatus;
      window.location.assign(url.href);
    }

    // Click navigation works even if constraint validation or a host/plugin
    // listener prevents a normal form submit. Keep the GET form as fallback.
    apply.addEventListener('click', navigate);
    if (apply.form) apply.form.addEventListener('submit', navigate);
    // After enhancement the button must not be treated as a native submit
    // control by Redmine or other plugins. The unenhanced HTML is still GET.
    apply.type = 'button';
    window.addEventListener('pageshow', reset);
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', initialize);
  else initialize();
}());
