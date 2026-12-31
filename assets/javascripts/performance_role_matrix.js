(function () {
  'use strict';
  document.querySelectorAll('[data-performance-role-levels]').forEach(function (section) {
    var roles = JSON.parse(section.dataset.performanceRoleLevels);
    section.querySelectorAll('select[data-saved-level]').forEach(function (select) {
      select.addEventListener('change', function () {
        var before = Number(select.dataset.savedLevel);
        var after = Number(select.value);
        var affected = roles.filter(function (role) {
          return role.levels.includes(before) !== role.levels.includes(after);
        });
        var gained = affected.filter(function (role) { return role.levels.includes(after); }).map(function (role) { return role.name; });
        var lost = affected.filter(function (role) { return role.levels.includes(before); }).map(function (role) { return role.name; });
        var output = select.nextElementSibling;
        output.textContent = before === after ? '' : affected.length ?
          [gained.length ? 'Roles gaining access: ' + gained.join(', ') : '',
            lost.length ? 'Roles losing access: ' + lost.join(', ') : ''].filter(Boolean).join('. ') :
          ' The same roles meet both levels.';
      });
    });
  });
  var permissions = document.getElementById('permissions');
  if (!permissions) return;

  var tabs = { tickets: 'Tickets', returns: 'Returns', time: 'Time', qa: 'QA / Testers' };
  var rows = Object.keys(tabs).map(function (tab) {
    var boxes = [1, 2, 3].map(function (level) {
      return document.getElementById('role_permissions_view_performance_' + tab + '_level_' + level);
    });
    return { name: tabs[tab], boxes: boxes };
  });
  if (rows.some(function (row) { return row.boxes.some(function (box) { return !box; }); })) return;

  var firstLabel = rows[0].boxes[0].closest('label');
  if (!firstLabel) return;
  var table = document.createElement('table');
  table.className = 'list';
  var caption = table.createCaption();
  caption.textContent = 'Performance Dashboard';
  var dashboardAccess = document.createElement('div');
  dashboardAccess.style.display = 'flex';
  dashboardAccess.style.flexWrap = 'wrap';
  ['live', 'periodic', 'qa'].forEach(function (section) {
    var box = document.getElementById('role_permissions_view_performance_' + section);
    var label = box && box.closest('label');
    if (label) dashboardAccess.appendChild(label);
  });
  caption.appendChild(dashboardAccess);
  var heading = table.createTHead().insertRow();
  ['Performance Tab', 'Detail Level 1', 'Detail Level 2', 'Detail Level 3'].forEach(function (name) {
    var header = document.createElement('th');
    header.scope = 'col';
    header.textContent = name;
    heading.appendChild(header);
  });
  var body = table.createTBody();
  firstLabel.before(table);
  rows.forEach(function (row) {
    var line = body.insertRow();
    var title = document.createElement('th');
    title.scope = 'row';
    title.textContent = row.name;
    line.appendChild(title);
    row.boxes.forEach(function (box, index) {
      var oldLabel = box.closest('label');
      box.setAttribute('aria-label', row.name + ' Detail Level ' + (index + 1));
      line.insertCell().appendChild(box);
      if (oldLabel) oldLabel.remove();
      box.addEventListener('change', function () {
        row.boxes.forEach(function (other, otherIndex) {
          if (box.checked && otherIndex < index) other.checked = true;
        });
      });
    });
  });
}());
