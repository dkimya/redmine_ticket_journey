# Deployment and verification

## Live candidate and discovery filtering (26 December 2026)

Standard Live Tickets, Returns and Time now default to a reduced candidate
and owner-discovery scope. No migration, index, service setting or permission
change is required. Ad-Hoc and other reports retain their existing paths.
Test on a configured **test Redmine root** with the plugin suite, including
`live_candidate_parity_test.rb` and `ticket_journey_performance_scan_test.rb`.
Never run the test suite against production data.

Capture before/after all three Live tabs and their drill-downs using identical
viewer, project, owners, report day, settings and unchanged source data. Require
matching team/individual metrics, trend points, contributor IDs, owner picker,
and five-month owner-change audit IDs and event dates. In particular, test a
ticket reassigned away within the audit window, an older reassignment, a
currently unowned ticket with booked hours, inactive requested owners,
nonmember active owners, hidden field/time/issue visibility and closed branches.
The independent selected-user logged-hours trend must include tickets outside
the current-owner population as before. Verify Periodic and Ad-Hoc regression
behavior as well. Warm multiple requests before comparing timings.

Monitor `Performance owner discovery`, `Live Tickets scan`, `Live Returns scan`,
`Live Time scan` and `Completed` in Puma logs, correlating request IDs. For example:

```bash
tail -n 0 -F /opt/redmine/log/puma.stdout.log | grep --line-buffered -E 'Performance owner discovery:|Live .*scan:|Periodic .*scan:|Completed [0-9]{3}'
```

Normal requests should show `mode=candidate`. For emergency fallback, set
`REDMINE_LIVE_CANDIDATE_FILTER=0` in the web-service environment and restart;
this restores the previous broad Live scan and discovery without affecting
Periodic. Remove the override to re-enable. An installed override of the native
issue custom-field reader automatically retains the prior path. Keep the prior
plugin files for rollback; no data rollback is needed.

## Periodic candidate filtering (26 December 2026)

The optimized path is **enabled by default**; deploying the files and
restarting requires no environment settings. No migration, indexes,
permissions or business settings change. Standard
Periodic Tickets, Returns and Time (including drill-downs) are covered; Ad-Hoc
and Developer of the Month are unchanged. Live has a separate optimization
described above. If an installed plugin
overrides the native issue custom-field reader, the full scan remains active.

1. On a configured **test Redmine root**, run the plugin suite (the candidate
   parity requests exercise both paths):
   `bundle exec rake redmine:plugins:test NAME=redmine_ticket_journey RAILS_ENV=test`.
   Never run the test suite against production data.
2. Before deploying, open all three Periodic tabs on the test web service and
   record report values, contributor IDs and `scan`/`Completed` log lines.
3. Deploy and restart, then repeat the identical requests on unchanged
   data/settings, using the same viewer/project/owners/dates and reporting day.
   Require `mode=candidate` in the scan logs. No environment variables are
   needed for this before/after comparison.
4. Independently reconcile team and per-owner metrics, trends, missing data,
   return reasons/counts, Time cost/owner hours/mix/rework and contributor IDs
   from the drill-downs. Include old carry-over tickets, an inactive selected
   owner, a nonmember active owner, booked-only tickets, zero/invalid time,
   restricted issue/field/time readers and closed project branches. Compare
   both single-owner and multi-owner requests. Warm up and compare repeated
   full-request timings, not solely the scan time.
5. Only after parity and runtime verification, deploy to the intended web
   service. Keep the prior plugin version. If needed, roll back by setting
   `REDMINE_PERIODIC_CANDIDATE_FILTER=0` and restarting; there is no data rollback.

Optional deeper comparison on the test web service only: set
`REDMINE_PERIODIC_SCAN_AUDIT=1` and `REDMINE_PERIODIC_CANDIDATE_FILTER=0`,
restart and capture the `parity` log lines. Remove the candidate override or
set it to `1`, restart and repeat. Require matching `sha256` and row counts
for each tab's full/candidate pair. The digest covers selected calculation
rows, picker IDs and Time monthly/work/rework/permission inputs, not rendered
HTML or unrelated live settings. A mismatch needs investigation (including
data or ordering changes). Remove both environment overrides once finished;
audit is disabled and optimization is enabled when variables are absent.

Only if needed, on the documented systemd host, environment variables may be set via
`sudo systemctl edit redmine` in a `[Service]` drop-in; change only these
variables, then `sudo systemctl daemon-reload` and `sudo systemctl restart redmine`.
Use `tail -n 0 -F /opt/redmine/log/puma.stdout.log | grep --line-buffered -E 'Periodic .* (scan:|parity:)|Completed [0-9]{3}'`.
The audit logs hashes and counts only, not report data.

## Developer of the Month report

The approved V10HA policy is available only as a **read-only acceptance preview**
in the Policy selector; V01HA remains the default. See [implementation register](developer-award-v10ha-implementation.md)
for the completed first stage and outstanding historical Age, review, baseline,
and official approval work. Do not activate or describe this preview as an
official award. No additional migration or permission is introduced by this
stage. Publish the updated `developer_award_apply.js` and verify Apply preserves
the policy selection and CSV matches the same preview. Verify that direct preview
decision POSTs are rejected; legacy decision behavior remains separate.

For the approved Live Delivery presentation, check Administration → Plugins →
PMO Dashboard → Configure → Delivery Minimum Threshold (%). Missing settings
use 93%; an explicit stored value (including an old 90%) is retained and must
be set to 93% by an authorized administrator for acceptance. Verify both Live
Delivery ratios and the associated trend label. Do not change other targets or
Periodic calculations. Test the four-return gate with complete and restricted
coverage; confirm no scores/rank/leader are produced while Net Ticket Age is
unavailable. The first official effective month must be explicitly versioned
after the full acceptance suite has passed.

Deploy the plugin and restart Redmine using the standard procedure below. This
feature requires the award decision migration (003) and assigns no role permissions. The report is linked
only from the permission-controlled Performance dashboard navigation, not from a
separate project-menu entry. Hadi/administrators can
grant **View Developer of the Month (confidential)** in Administration → Roles
and permissions, only to intended reviewers. The role also needs the configured
Tickets, Returns and Time comparison/headline and relevant drill-down levels
(default return-incident evidence requires Level 3), and normal issue/time
permissions. Configure optional award weights, targets and eligibility thresholds
in the plugin settings; this is not a grant mechanism.

After updating the plugin, run the standard plugin migration from the Redmine
root before serving the new report:

```bash
RAILS_ENV=production bundle exec rake redmine:plugins:migrate NAME=redmine_ticket_journey
```

Grant **Manage Developer of the Month review decisions (confidential)** only
to authorized managers, in addition to their existing award view and source
permissions. A view-only reviewer can inspect ticket problems and decision
history but cannot submit decisions. Verify POST authorization, issue/month/
criterion validation, stale-form rejection, mandatory reasons, exclusion,
acceptance and reopening. Check original versus adjusted totals, unchanged
Periodic sources, empty-denominator and access-gap guards, and CSV audit history.
Use a configured test Redmine installation for write-path regression testing.

The confidential permission is required on the selected report project, not
separately on every descendant contributing to that report. PMO, Performance
and the award share the current visible, Dashboard-enabled project hierarchy
outside closed branches. Descendants still require the applicable Performance
source levels and native data visibility; direct child award URLs still require
a child award grant. Check disabled modules, enabled grandchildren under a
disabled open parent, closed branches and explicitly narrowed PMO filters.

Test with an administrator, ordinary Performance viewer, award-only viewer,
authorized reviewer, and a child project without the award grant. Verify both
navigation and direct `/projects/:project_id/performance/developer_of_the_month`
HTML/CSV requests, including invalid/current month, unselected/invalid roster,
scope equality for source links, and incomplete time visibility. Reconcile all
four metrics with matching Periodic tabs on the test host. Check score/pending/
tie boundaries, QA escalation, exports and desktop/mobile presentation. Do not
use production data for tests or treat a provisional export as official approval.

If a project-scope mismatch is reported, expand the scope comparison and review
the source-only project IDs with the administrator. Verify enabled modules and
the intended reviewer's source permissions in those projects; grant access only
if authorized. Compare the same owner/month and login, including
ExpectedIDs and CompletedIDs in the award CSV against Periodic Tickets. A
partial award scope must not earn points for the affected criteria.

After Apply, verify the refresh indicator and a GET with `month` and repeated
`owner_ids[]` parameters. For slow responses, match `Developer of the Month:
calculating ...`, `Developer of the Month scan: ...` and `Completed ...` log lines
by request ID. Publish updated plugin assets, including `developer_award_apply.js`,
and hard-refresh the browser. With JavaScript enabled, Apply explicitly builds
the GET URL from the native picker values rather than relying on form submit
handlers; invalid or missing inputs display validation errors. Verify the new
script loads successfully and the URL includes all selected IDs. The native GET
form remains the no-JavaScript fallback.

## Performance detail levels

The section-access migration grants Live and Periodic to existing roles with
Performance detail grants, and QA / Testers to roles with QA detail grants.
Verify denied modes and QA tabs through saved links and drill-downs, plus
navigation for roles with only Periodic or Ad-Hoc access.

The Ad-Hoc permission migration grants **View Ad-Hoc Report** to Project
Manager. Verify a saved Ad-Hoc drill-down returns 403 for a role without that
grant, while Live and Periodic links still follow their existing permissions.

Run the plugin migrations and publish the updated plugin assets. The migration
preserves current access by making previously inherited lower levels explicit.
Review and narrow those grants in Roles and permissions.
Configure starting levels under PMO Dashboard → Configure → Performance Dashboard
— Detail Levels. Verify with non-admin roles at Levels 1, 2 and 3, including
Ad-Hoc Live and Periodic links, a child project with a lower grant, restricted
return audits and QA correction actions.

## V02HA Live Time and deadline cutoff

On a configured test Redmine instance, verify standard Live Tickets, Live Time,
and Periodic Tickets for a past cutoff equal to the Due Date and today's cutoff
equal to the Due Date. The former shows 0 days overdue and the latter gives the
ticket the rest of the day to close. Verify Periodic debt and Ad-Hoc reports
retain their existing calculations. Exercise the contributor and overdue links,
owner-share settings, permissions and desktop/mobile layouts. Reconcile the
December 11 Mehrdad example using the same viewer's visible time entries.

## Periodic Time SQL benchmark

Keep `idx_time_entries_issue_spent_on` and the MariaDB buffer settings in both
runs. With the index in place, the reported baseline is 8.46 s total, 5.18 s
ActiveRecord and about 1,507 queries (previously 10.60 s and 7.14 s).

On the benchmark host, enable `REDMINE_PERIODIC_TIME_SQL_PROFILE=1` in the Redmine
web process environment and restart it. For a profiled baseline, deploy the
controller change with the existing `TicketJourneyPeriodicTime` model. Then
deploy the updated model and repeat with the same project, signed-in viewer,
owner Arman Hosseini (`1914`), RSD `2026-09-01`, RED `2026-10-31` and As of
`2026-11-19`. Use the full Periodic Time page. Warm up each version and compare
the median of several requests.

Match the `Periodic Time SQL profile` log line to the request ID. Each bucket
reports uncached `sql.active_record` events and their elapsed milliseconds.
`time_entries` covers the main `load_hours` calls, `monthly_time_entries` covers
the additional owner-only calls, `custom_fields` covers batch field loading and
visibility checks, and `rework` covers lifetime time-entry loading and
classification. `other` covers the rest of the profiled action and rendering.
The profile starts after initial filters and member selection. Use the Rails
request completion line for full-request timing. Remove the environment variable
and restart the web process when profiling is complete.

The full loader issues three aggregates per batch in place of six. The
owner-only loader issues one in place of two. Compare ticket costs, booked-user
hours, activity-mix totals and invalid-entry counts across the two versions. Run
the Ruby regressions only on a configured test Redmine, including restricted
viewers and batches with both valid and invalid entries in the same group.

## QA pilot and Project Manager access

On a configured test Redmine host, deploy the plugin and run its migration:

```bash
bundle exec rake redmine:plugins:migrate NAME=redmine_ticket_journey RAILS_ENV=test
```

Restart Redmine. In Administration → Roles and permissions → Project Manager,
enable **Performance Dashboard** and **Manage QA scoring corrections** under
Dashboard. The plugin does not change role grants. Correction access is checked
on both the dashboard project and the ticket project.

Verify the Bug field Detected By has QA, Customer and Other choices. Confirm
Bug Source, Return Reason, Complexity Weight, workflows and the Test / QA /
Feedback activity on the demo project. Check whether consecutive returns with
the same reason each record it in their own journal. Missing event reasons show
as pending. The new Return Reason workflow below replaces the initial pilot's
absence of fresh-reason enforcement.

### Historical return reason assignments

Apply plugin migration 005 before serving the updated reports. From the
configured **test** Redmine root:

```bash
bundle exec rake redmine:plugins:migrate NAME=redmine_ticket_journey RAILS_ENV=test
bundle exec rake redmine:plugins:test NAME=redmine_ticket_journey RAILS_ENV=test
```

After verified deployment, grant **Assign historical return reasons** under
Dashboard only to approved reviewers (on both the report and relevant ticket
projects). This is separate from **Manage QA scoring corrections**; no role
receives the new grant automatically. Restart Redmine after deployment.
On a test ticket with two historical returns, assign one missing reason from
QA review, verify the exact incident in PMO Ticket Details, revise it and check
the timestamped audit. Validate known original reasons cannot be overwritten,
invalid choices/blank explanations fail, unrelated incident IDs fail, and
read-only or hidden field/private-journal users cannot write or see hidden
assignments. Test applicable trackers, nested projects and unauthorized POSTs.
Verify Caused Side Effect resolves the QA review without penalty; False QA Pass
applies only to the eligible preceding pass; Merge / Integration Conflict
changes only the adjusted Returns classification, not the incident count.
Compare Live, Periodic, historical cutoff, trends, raw Quality, legacy PMO
reports and native Return Count. Verify original journal and current CF 66
remain unchanged. Check full web requests and layout on the installed plugins.
Production migration and restart follow the normal backed-up release procedure
only after the configured test host passes; no production test suite execution.

### Mandatory Return Reason on new returns

Before rollout, verify that CF 66 is the existing single-value Return Reason
field with valid choices, available to every applicable project/tracker. In
Administration → Workflow → Field permissions, select each applicable tracker
and role, and set Return Reason to Required for Returned. Ensure users who can
transition to Returned can see and edit the field; verify multi-role accounts.
Do not make other statuses require a reason or clear saved values. The plugin
does not change administrator workflow settings or role grants automatically.

The implementation is global for persisted tickets with this field enabled; it
does not depend on Dashboard access. It validates the native safe attributes
and requires a new journal for the return. The ordinary HTML issue form uses
`return_reason_workflow.js` and a fresh selection confirmation; JavaScript must
be available for that form's return transitions. API JSON/XML and bulk edit
requests must explicitly submit CF 66 (a valid single reason) together with
the new status; a bulk status-only context menu or integration is rejected.
Existing integrations that use direct model updates must use native issue
safe attributes and a new journal. Direct database writes and deliberate
validation bypasses are not supported update paths. Publish the plugin assets
and restart Redmine before testing; no new migration is needed for this change.

On a configured test installation, check each applicable tracker and role:
no reason, existing old value, changed reason, the same reason twice, invalid
or hidden/read-only field, ordinary updates while Returned, leaving Returned,
cancelled transitions and native AJAX refresh after status changes. Check both
single issue HTML and API JSON/XML, bulk edits including mixed permissions,
and context menu returns. Verify failures do not save the status or journal,
successful returns record exactly one status detail and one CF 66 reason detail
in the same visible journal (also with private notes), and the Return Count
increases only for its existing qualifying transitions. Compare legacy PMO,
Performance Live/Periodic Returns, QA scoring, and Developer of the Month with
the same inputs. Check the Corrections column with missing-only rows, authorized
actions, read-only accessible history and hidden reasons. Do not roll out
without passing the host regression suite and these installed-plugin checks.

Run the plugin test suite on this test host. Check both QA views as Project
Manager and as a read-only viewer, including child project access. Exclude and
reinstate a return and verify the totals, audit history, original journal and
existing Returns and Time reports.

For the tester filter, check that an existing QA or QA-L2 role is assigned to the
intended users in the project hierarchy. With two testers who worked on the same
ticket, compare the full team view, each individual selection, and both testers
selected together. Verify that credits, penalties and booked time follow their
respective actors and the ticket's CW is counted once in the selected totals.
In both QA views, reconcile the linked tester, Tested by Other Roles, and Unassigned
queue counts with the team total. Verify a ticket reassigned after the cutoff
appears under the earlier assignee. Confirm Task (Business Jobs) contributes
only to Task Feedback time, including visible manager-logged testing entries.

## Live Time owner leaderboard

Deploy the controller, Time model, new TimeTrends model, Time view, new
time_owner_trends partial and performance stylesheet together; keep the shared
leaderboard JavaScript available. No migration or setting change. On TEST Redmine
run plugin tests and verify five completed months, including leap February,
zero-log months, multi-owner cross-ticket work, booked user versus entry author,
reassignments, historical closures/reopenings, Ongoing open inclusion and paired
weight/time exclusions. Confirm independent chart legends, point tooltips,
coverage tables, mobile scroll/legend layout and absence on initial/drill-down
requests. Weekly logs must include tickets outside the selected-owner candidates,
while still respecting project/issue/time visibility. Compare Area 3 owner totals
before/after the date-grouped query change. Measure latency/memory for large
project hierarchies and long ticket histories. Ruby/host/deployed checks pending.

## Live owner-time comparison

Deploy the Performance controller, Time model, settings module/form, Time view and
new owner-time partial together. No migration required. Missing owner-share setting
defaults to 90%; verify settings save, rejection outside 0–100 and valid zero.
On test Redmine verify multiple owners' entries on the same ticket count only for
its current owner, reassignment, no-entry zero versus unavailable permission,
historical cutoff, active/Ongoing/Archived totals and paired estimate/SV sets.
Run plugin tests from the configured test host. Check full requests and responsive
layout, plus added query cost on the installed plugin set. These checks have not
been run locally without Ruby/Redmine.

## V5 Part 4 implementation — 2026-10-28

Deploy the changed controllers, models, helpers, views, settings module and init.rb
together, then restart the host process. No migration, new field or enumeration is
needed. Blank/absent stored Time targets use effective defaults 7/3/90 without
rewriting settings; explicit overrides, including valid zero, remain intact. The
ratio retains its existing stored key. Existing Development activities (including
project-specific records) are resolved automatically; previously supplied IDs
9/20/29 remain stored and are not rewritten.

On a configured TEST Redmine, run the plugin test task, verify full requests and
review activity/user/package/tracker totals against source time entries. Confirm
expected + other + archived + ongoing plus On-Hold/unknown review categories
reconcile, archived/ongoing effort earns no delivery credit, and Ongoing is absent
from aging buckets/averages while remaining in appropriate counts and paid totals.
Review desktop/mobile layout and trend explanations together after deployment.
These changes have not been verified on the server; local JavaScript and whitespace
checks do not validate Ruby behavior or installed-plugin compatibility.

## Periodic owner-trend legend — 2026-10-28

Deploy the Periodic Tickets page, shared periodic trend partial and helper together;
restart through the host process. The page now loads the existing leaderboard
script and reuses its responsive legend styles; no migration or setting is needed.
Verify both Tickets and Complexity Weight owner charts: one button per owner,
all visible initially, both expected/completed polylines AND point links hidden
together, keyboard focus/pressed labels, chart-independent toggles, legend below
on narrow screens, and unchanged breakdown values/drill-downs. Team charts keep
their static legend. Eleven JavaScript checks and diff checks pass locally; Ruby
request assertions are updated but unrun without test Redmine. Deployed layout
and full request verification remain pending.

## Part 3 activity and archived time — 2026-10-28

Deploy the Periodic Time and new TimeMix models, controller/helper, new mix views,
Time views, settings/default/validation changes together. Restart through the host
process. No migration or custom field. See [Time rules](periodic-time-spec.md).

1. Configure existing Development activity IDs, including applicable project
   overrides, in plugin settings. Empty mapping keeps development ratios N/A and
   exposes all activity shares. The 90% working estimate does not set a target;
   owner share and DTC targets remain separately configurable. Test clearing the
   multi-select and rejecting invalid/nonexistent IDs.
2. Run the full plugin tests from a configured TEST Redmine root. Ruby coverage is
   unrun locally; eleven local JavaScript navigation/legend checks and diff checks
   pass. Never use production data for tests.
3. Reconcile selected users' hours across completed expected, unfinished expected,
   other, archived, On-Hold/Ongoing and hidden-owner categories. Archived/excluded
   hours must count toward personal total/daily hours with no delivery/CW credit.
   Reassignment must not move booked users' historical entries.
4. Verify all-contributor expected-package and archived-ticket donuts separately
   from selected-user donuts. Include QA/other users outside selected owners, work
   before RSD, after RED and backdated records. Activity mix uses period work dates;
   ticket-cost cards use all direct cost through RED. Never add overlapping scopes.
5. Inspect package-owner × tracker development and owner-booked shares, and logged
   user × tracker activity mix, including a real 0 development share, no hours,
   missing mapping, invalid time and permission gaps. No partial ratio should look
   complete. Hidden Ticket Owner must not enter package attribution or leak names.
6. Check exact scope/activity/user/category/tracker/package-owner contributor links,
   work-date groups, sorting/grouping/pagination/Back and native unique-ID handoff.
   Metadata should come only from visible contributors in scope. The existing
   owner-change review is recorded history, not proof a change followed log creation.
7. Review CEO readability of completion versus logged-work dates, example labels,
   collapsed owner/package/archive details, responsive donut legends and numeric
   precision. Both views stay in the same page. Inspect actual request exceptions.
8. Recheck all installed-plugin/native query/CSV/issue/My page and affected reports.
   Measure memory/latency with realistic issue/user/activity/day volume: batched
   queries still retain selected aggregates. Existing screenshots do not verify
   these new panels, total-hour semantics or source data.

## Part 2 Returns changes — 2026-10-28

Deploy the shared Returns and Periodic Returns/Tickets models, controller/helper,
shared metric/comparison/trend/audit views and navigation together. Restart through
the existing host process. No migration, field, counter or setting is added. See
[the confirmed Returns spec](periodic-returns-spec.md). The Returns tab is plain;
passive confirmation text is in the page/notes; Time remains provisional.

1. Run plugin tests from a configured TEST Redmine root. Ruby tests are unrun
   locally without Ruby/Redmine. Eleven local JavaScript checks and diff checks pass.
2. Test 3 non-Merge incidents / 2 returned tickets = 1.5, including a merge-only
   ticket in the denominator. Do not divide by all open tickets or multiply by 100.
   Check primary and adjusted cards, owner/team tables and numeric trends on Live,
   Periodic Expected Done and Total Done, with Other Done kept separate.
3. Verify merge-only returns give adjusted 0 with primary >0; no returned tickets
   give N/A (not applicable) with incident/ticket counts 0. Distinguish an empty
   population. Missing/hidden reasons give unavailable adjusted data, with known
   counts labelled partial; primary and distributions remain usable.
4. Inspect numerator, all-returned denominator and unavailable-reason contributor
   lists, including merge-only membership, event filtering, owner/range/cohort
   context, sorting/grouping/pagination/Back and native Issues handoff.
5. Confirm pre-RSD incidents count and post-RED incidents do not. Weekly/monthly
   completion cohorts partition Expected Done; their incident/non-Merge counts
   reconcile. Live repeats use open tickets at the selected date; Periodic repeats
   use the exact completed expected population. Native Return Count is unchanged.
6. Check separate archived/on-hold period-history lists, including tickets restored
   to active before RED or now. Current excluded statuses remain outside results.
7. Verify full installed-plugin requests, permission boundaries, zero/unknown SVG
   points, independent chart legends, narrow layouts, native queries/CSV and actual
   memory/latency. Earlier screenshots do not verify these revisions.

## Hadi-confirmed Part 1 changes — 2026-10-28

Deploy the shared Periodic Tickets model, Time eligibility change, Performance
controller/views/tabs, and PMO Ticket Owner Performance controller/view together.
Restart Redmine and hard-refresh. No schema, settings or stored-event migration.
The tab is labelled Tickets without a confirmation badge; confirmation is noted
in the page text and calculation notes. User-facing notices use passive wording
without personal names. Returns/Time-specific rules remain provisional.
See [the current Tickets specification](periodic-tickets-spec.md).

1. Run the complete plugin tests from a configured TEST Redmine root. Added Ruby
   unit/history/request and PMO boundary tests are unrun locally without Ruby.
   Eleven JavaScript navigation/legend checks pass; `git diff --check` passes.
2. Inspect latest To-Do for current owner after multiple entries/reassignments,
   including same-journal changes and reassignment after RED. No initial-status,
   creation-date or missing-date fallback. Due-in-period commitments still count
   without To-Do, but hotfix classification requires valid To-Do and due <= RED.
3. Reopen a test ticket after RED: prior delivery/Returns/time cost/DTC/efficiency
   output must disappear while current status is not Done; logged effort must
   remain in unfinished expected effort unless the current status is excluded.
4. Check current On-Hold/Ongoing/Archived exclusions, historical open status versus
   current eligibility, and exact excluded-during-period explanations. Inspect
   Expected = Completed + Debt after exclusions across all three sections.
5. Verify Extraordinary links, reasons, latest To-Do, RED/current status, new-work
   subsets, per-owner Other Done Extra/Unplanned, sorting/grouping/pagination/Back
   and full-set native Issues handoff under restricted issue/field visibility.
   Recorded due edits diagnose irregularity without restoring historical values.
6. PMO: due on RSD belongs to new commitment, due before RSD to opening debt;
   closures on RSD qualify. Current reopened tickets cannot count as delivered.
   Check single-day periods and historical reruns with current-field edits.
7. Verify all installed-plugin requests, native issue/My page/Issues/query/CSV
   integration, deployed layout and measured memory/latency on test data. These
   changes are not verified by earlier screenshots or partial renders.

## Periodic Time — 2026-10-28

Deploy the new Periodic Time model/views with controller/helper, shared tabs,
settings validation/view/defaults and performance.css. Reuse existing calendar,
owner picker, navigation and leaderboard scripts. Restart Redmine and publish
assets through the normal host process; hard-refresh. No migration or field is
required. All Periodic sections are provisional; older Time Planned checks below
are superseded. Keep the provisional notice and [Time rules](periodic-time-spec.md).

1. Configure optional DTC/priority DTC targets and owner-share % under plugin
   settings. Blank stays N/A; do not copy illustrative design values as defaults.
   Verify weekday/holiday/default hours and optional weekly-hours field mapping.
2. Run `bundle exec rake redmine:plugins:test NAME=redmine_ticket_journey RAILS_ENV=test`
   from a configured **test Redmine root**, never on production data. Ruby is not
   installed locally; the added Ruby unit/settings/helper/request tests are unrun.
   Eleven local JavaScript navigation/legend checks pass.
3. Initial Time navigation must avoid issue/history/time scans. Apply retains
   dates/owners across sections. Reconcile expected/done/other/debt with Tickets.
   Compare all eight metrics and exact contributor lists against source data.
4. Check booked user `user_id` versus entry creator `author_id`, reassignment and
   cross-owner work. Lifetime direct ticket cost includes pre-RSD work through
   RED from all users; personal time uses selected users' in-period `spent_on`.
   Verify backdated/future entries, unlinked/out-of-scope exclusions and raw versus
   paired totals. Unfinished expected hours must reconcile and affect efficiency.
5. Check missing estimates/weights/targets, authorized zero entries, invalid hours,
   hidden Ticket Owner, mixed project time permissions, zero workdays and weekly
   hour fallback. Unknown values must not look like healthy zeros. Team rates
   must recompute from underlying totals, not owner averages.
6. Verify per-owner Extra Work with nonempty completed package and no RED debt;
   empty packages do not qualify. Mixed team Extra/Unplanned must stay separate.
   Cost allowance boundaries are amber/red; CW/h deviation is provisionally A−P.
7. Verify partial Monday-based weeks and >120-day calendar-month intervals,
   fixed RED portfolios, completion-cohort costs versus work-date personal hours,
   exact values, N/A gaps, contributor links and paired actual/plan legend toggles.
   No weekly owner-share budget should be invented.
8. Inspect new-tab detail sorting/grouping/pagination, logged versus current owner,
   work-date totals, range/Back and unique-ID native Issues handoff. Check wide and
   narrow screens, keyboard access and actual request exceptions. Measure memory
   and latency on representative test data, including large ranges/owner counts.
9. Recheck Live and Periodic Tickets/Returns, ticket page, My page, Issues, saved
   queries, numeric Return Count sorting/filtering and selected-column CSV with
   the installed plugins. Successful partial rendering alone is insufficient.

## Periodic Returns and Live metric change — 2026-10-28

Deploy the new TicketJourneyPeriodicReturns model and Periodic Returns views with
the changed Tickets/history and Live Returns models, controller/helper, shared
tabs/distribution/audit/leaderboard/trend partials and performance.css together.
Reuse the existing performance_leaderboard.js for owner toggles. Restart Redmine,
publish assets through the host's existing process, and hard-refresh. No migrations,
new fields, settings or permissions are required. Keep the provisional notice
visible; [the specification](periodic-returns-spec.md) documents Hadi-pending choices.

1. Initial Periodic Returns must render filters without issue/history scans. Apply
   must retain RSD/RED/owners across tabs and show expected/total-done populations
   matching Tickets' exact Completed from Expectation/Total Actual Done sets.
   Periodic Time must remain Planned and scan-free.
2. Verify the 12-done/5-returned/8-incident example gives 1.6, not 66.7% or 160%.
   Check zero completed tickets separately from completed tickets with zero returns:
   both metric values are N/A, with different population explanations and explicit
   zero incidents. Verify 3+ means >=4 and 2+ repeats means >=3. Consecutive donut
   denominator must be repeat tickets only, not all returned tickets.
3. Inspect a completion with returns before RSD, on RED, and after RED. Full history
   through RED counts; later events do not. Confirm existing stage-family rules,
   duplicate journal-detail protection, accumulated repeats, Merge Conflict
   inclusion and hidden/missing reason behavior. Inspect the actual Merge /
   Integration Conflict option in audits and legacy non-Merge calculations.
4. Verify weekly completion cohorts partition the final expected-done set, including
   partial Monday-based weeks, equal RSD/RED, month/year/leap-day boundaries and
   >120-day calendar-month intervals. Population, returned counts and incident sums
   must reconcile to headline totals. No future or opening-debt cohort. Each
   point's full through-RED return history is disclosed; gaps mean N/A.
5. Multi-owner: include a zero-output owner and different returned-ticket counts.
   Team ratio must use combined counts. Confirm owner-only links do not retain a
   competing team owner_ids parameter. Hide/show owner trend lines by keyboard;
   the team line and values table must remain available. Check top tables default
   collapsed, narrow screens, contrast, labels, hover/focus values and no percent
   suffix on primary metrics. Distribution percentages remain percentages.
6. Verify every card/bucket/bar/table/point contributor list, including Other Done,
   completion date, classification, reason flags, journal links, selected range,
   cohort, sorting/grouping/pagination/Back and full-set native Issues handoff.
   Large ID-list URL limits remain. Recheck restricted/inactive/blank/hidden-owner,
   issue and reason visibility with the installed plugin set.
7. Live: unchanged open population/distributions; primary metric = incidents /
   returned open tickets at the chosen date and each of five month ends. Compare
   cards, owner comparison and leaderboard. No old threshold lines or percentage
   suffix. Legacy non-Merge percentage remains separate with its original all-open
   denominator and unknown-reason guard; do not plot mixed units on one axis.
8. Recheck Live Tickets/Time, Periodic Tickets, native ticket/My page/Issues/saved
   queries/Return Count numeric filtering/sorting and selected-column CSV. Run
   `bundle exec rake redmine:plugins:test NAME=redmine_ticket_journey RAILS_ENV=test`
   only from a configured test Redmine root, never against production data.
   Measure full-request latency and peak memory; selected ticket/event retention
   still grows and history batching alone does not establish safe performance.

Local result: ten JavaScript tests and git diff --check pass. Ruby/request,
deployed visual/installed-plugin and service performance verification are pending.

## Periodic Tickets — provisional implementation, 2026-10-27

Deploy the new TicketJourneyPeriodicTickets model, controller/helper changes,
Periodic views/partials, shared tabs and performance.css together. Restart Redmine,
publish assets through the existing host process and hard-refresh. No settings,
fields, migrations or new permission are required. The provisional badge and
calculation notes must remain visible pending Hadi's review. See
[the specification](periodic-tickets-spec.md) for the authorized defaults.

1. Verify RSD/RED and owner controls on all Periodic sections. Apply/section links
   preserve ranges; Live retains its separate As of Date. Check malformed dates,
   RSD after RED, future RED, equal dates, leap/month/year boundaries and permission
   failures. Invalid dates return 422. Initial Tickets and all Returns/Time pages
   must not scan histories; Returns/Time stay Planned.
2. Compare an opening-debt ticket, a scheduled task assigned before RSD, and an
   in-period assigned Immediate/Hot Fix with no due date. Check category precedence,
   a future-due hotfix, a missing assignment record and a ticket already closed at
   opening. No duplicate expectation contributions or creation-date fallback.
3. Check Done on RSD and RED, reopened before/after RED, no recorded completion,
   and Archived/Ongoing/On-Hold at RED versus different current statuses. Verify
   Expected = Completed from Expectation + Debt and Actual = Completed + Other Done
   for counts and weights. Unverified completion stays unresolved with a review
   link; Still Open Now remains a current subset of RED debt. PMO rules stay intact.
4. Reassign current owner and change current due/weight/priority: past reruns may
   change as documented. Test blank/hidden owner, hidden/nonpositive/missing weights,
   restricted projects/issues and inactive saved-owner reports. No hidden values
   should be exposed through totals, selector discovery or detail lists.
5. Multi-owner view: include an owner with zero output, sum each category against
   the team values, and calculate team deviations from combined totals rather than
   average percentages. Each owner link must select only that owner, without a
   competing team owner_ids parameter. Check missing weights and zero-plan N/A.
6. Verify collapsed top summary tables, seven KPI cards, comparisons, completion
   donut, debt follow-up, stacked actual-owner bars, centered deviation bars, team
   and individual ticket/CW trends on desktop/narrow screens and keyboard use.
   Opening debt is present at the opening point; final points equal cards. Check
   partial Monday-based weeks and month-end buckets for periods over 120 days.
7. Open numeric/bar/SVG point/detail-table links in new tabs. Check full period,
   owners and trend bucket in the URL, exact contributor IDs, sorting, grouping,
   100-row pagination, Back and whole-set native Issues links. Large ID-list URL
   limitations remain. Current issue/field visibility must still apply.
8. Run plugin tests only in a configured test Redmine root, never production.
   Measure full-request time and peak memory on the installed plugin set. Recheck
   Live Tickets/Returns/Time, ticket page, My page, Issues, saved queries, numeric
   Return Count filtering/sorting and selected-column CSV. Local Ruby/request and
   deployed visual/performance verification have not been performed.

Observed host: `/opt/redmine`, plugin `/opt/redmine/plugins/redmine_ticket_journey`, Puma under `redmine.service`, nginx proxy. Logs showed Ruby 3.3.4 and Rails 7.2.3; observations are not a support matrix.

## Deploy

1. Review the diff; retain the previous plugin version for rollback. Copy intended changes to the plugin directory using the existing deployment process. Transfer credentials/mechanism are not documented here.
2. The documented due-date, carry-over, returns, points, and layout changes add **no migrations, fields, or backfill**. Do not run blanket plugin migrations for them; reassess if future changes add migrations.
3. Restart the application, not just nginx:
   ```bash
   sudo systemctl restart redmine
   systemctl status redmine --no-pager
   ```
4. Hard-refresh for CSS/JavaScript changes. Plugin assets must reach the served location through the host's existing asset deployment process. The exact asset/precompile procedure is unconfirmed; restart alone may not republish CSS.

## Verify

- Open Tickets: New and On-Hold at the selected date must be absent from counts, weights, donut breakdowns, Due Soon, and open drill-downs. Stopped lists Pending only. Compare a currently On-Hold ticket against an earlier In Progress snapshot. Verify group counts sum to Total Open and Section 2 retains existing totals.

- Performance header: dashboard type, report section, then title/filters, all inside blue header. Switch categories/sections and Apply: owners/date persist; Periodic and Returns/Time show Planned with no metrics. Existing Live Tickets and drill-downs still work. Check narrow-screen wrapping and keyboard navigation.

- Combined monthly view: targets 10/20 should average to 15; actuals use combined totals ÷ 3 ÷ 2 owners. Include an owner with no deliveries. Remove one owner’s point target: only point target/deviation becomes unavailable, with its name; ticket comparison remains. Verify public/private target visibility and intact combined contributor lists.

- Monthly metrics: As of 15 October 2026 must show 1 July–30 September 2026 for both metrics; totals divide by 3. Check contributor links, zero-delivery months, month/year boundaries, unchanged cumulative ratios, and per-owner actual/target means for multiple owners. No migration is required.

- Performance drill-down: default list has no group headings. Change columns/grouping, sort, and paginate; check choices persist and totals still span all results. Compare historical Owner/Status against the native Issues link's current values. Confirm its ticket IDs include all pages and native issue visibility remains enforced.

For the new Performance page, also follow [Performance setup and verification](performance-setup.md). It requires separate role grants and administrator configuration of existing/new User target fields. Monthly windows require no Day 0 setup. No migration or automatic field creation is included.

- Ticket page, My page, and Issues work with Kanban Block and Return Count.
- Select Return Count under Options → Columns; check numeric filtering, sorting, saved queries, and CSV. Compare a sample against journal history/lifetime report.
- Check current due dates, carry-over boundaries, points/missing-weight links, and completion/debt totals in affected reports.
- Visually check placement below Invoiced? (right-column fallback if absent), summary Points, and split end-status tables. These later layout changes lack explicit server confirmation in the conversation.
- Runner checks supplement web checks: count/partial rendering previously passed while full issue requests failed.
- Tickets Time Report: confirm placement before journey sections, activity changes without changing ticket population, current estimates, lifetime direct hours, total ratio exclusions, and matching Time CSV. Test a restricted time-view user and a parent/child ticket pair to check visibility and rollups.

## Logs and rollback

On this host, failed web requests did not update `production.log`; Puma logs contained the traces. Capture a new request:

```bash
cd /opt/redmine
tail -n 0 -F log/puma.stdout.log log/puma.stderr.log
```

Refresh once, then Ctrl+C. Share the exception, request ID, and relevant stack frames; omit credentials/cookies/private content. Startup deprecation warnings alone do not explain a 500.

Service/startup diagnostics: `sudo journalctl -u redmine -n 100 --no-pager`. `log/production.log` still contains startup messages. Puma stdout was about 1.2 GB when inspected; confirm log rotation separately without deleting logs during diagnosis.

Rollback: restore the previous compatible plugin files together, restart `redmine.service`, and repeat affected-page verification.

## Performance Returns verification
Deploy the new calculation model, views/partials and CSS along with controller/helper/shared history changes, then restart Redmine and hard-refresh assets. No migration or additional field/permission is needed. Select Live Dashboard → Returns. Check initial page does not scan before Apply, owner/date context across tabs, inherited projects, inactive dropdown exclusion, permissions and hidden issue/owner/reason fields. Compare each bucket and owner Total against journal events, including returns after the selected date, same-stage repeats across QA/Final Check, Merge Conflict reason changes, missing reasons and empty populations. Verify 3+ means >=4 and 2+ means >=3, ratios can exceed 100%, and pagination/grouping/sorting/back/Issues links preserve scope. Check native lifetime Return Count and Tickets/My page/Issues/saved queries/CSV still work. Run the plugin suite only in the configured test Redmine root, never production. Measure service memory and one Returns request with the installed plugin set; a partial render alone is insufficient.

- Returns consistency: for unchanged owner/date/project/permissions, Tickets Total Open must equal Returns Open Tickets, including Ongoing. Compare matching ID sets and confirm zero-return Ongoing tickets enter the 0 bucket and both ratio denominators. Tickets Section 2 delivery still excludes Ongoing independently.

- Returns trend: select 21 October 2026 and verify May 31, June 30, July 31, August 31 and September 30. Compare each monthly value to the Returns cards when separately running that month-end date with identical owners/project/permissions. Check tickets closed/reassigned after each point, month/year/leap-year boundaries, zero open tickets, missing/hidden reasons and ratios above 100%. Check hover values, keyboard-accessible point labels, the expandable exact-values table, overlapping lines and narrow screens. Confirm the chart is below both Section 3 cards and absent on initial filters-only pages and drill-downs. Compare candidate-scan timing and peak service memory before/after on the installed plugin set. Deploy the new `_return_trend.html.erb` partial with model/controller/helper/CSS changes; no migrations or new settings are required.

- Tickets delivery trend: deploy the new _delivery_trend.html.erb partial with model/controller/helper/view/CSS changes, restart and publish assets normally. With As of 21 October 2026 check May 31, June 30, July 31, August 31, September 30 against separate reports at those dates. Verify reassignment, closure/reopening, Archived/Ongoing, missing due dates and hidden/missing weights. Check fixed 0%-100% axis, configured target at 0/90/100%, overlapping lines, gaps, hover/table values and narrow screens. Confirm monthly output averages and Returns remain unchanged, no trend scan on initial navigation or drill-downs, and measure candidate-scan latency/memory. Run plugin tests only in a test Redmine installation.

- Tickets output trends: deploy _monthly_delivery_trend.html.erb with the controller/model/helper/index/CSS changes. On desktop verify ratio trend left, two output charts right; narrow screens stack panels. September point must average July-September, May point March-May. Verify exact window boundaries, current weights, missing completion dates, missing weights, reopened/Archived/Ongoing exclusions, historical ownership and tickets without due dates. Two owners divide combined output by 3 then 2, keeping a zero-delivery owner. Check mean employee target lines, one missing target and separate numeric scales. Monthly cards and ratio points must retain their prior values. Measure latency/memory after deployment; no extra database scans or schema changes were added.

- Monthly output correction supersedes the rolling-average instructions above: September point counts September deliveries only; the cards above retain July-September averages. Verify month start/end inclusivity, zero-delivery months and per-owner output/targets. Deploy the new owner_changes.html.erb audit too. Test owner changes on May 1 and September 30, outside-window/no-op/unselected-owner edits, blank assignments, multiple changes on one ticket, currently reassigned tickets, hidden owner fields and issue visibility. The conditional note must count unique tickets and preserve owner/date in its paginated journal-linked audit. Check initial page/Returns stay unaffected and measure RAM/latency.

- Current-owner policy: reassign one fixture ticket from A to B after the test report's RED. Rerun Performance Tickets/Returns, monthly cards/trends/drill-downs and PMO Ticket Owner Performance. Verify all ticket counts/points, beginning debt A, commitments B/C, delivery H/T, end debt I, activity and returns move to B while historical statuses/dates and global totals remain unchanged. PMO ticket activity/rework follows current owner even when old owner authored/logged it; native time/journal users must be unchanged. Clear current owner: no fallback to A. Check current-role/locked-user filters, hidden owner fields, and both owner-change audits (initial assignments excluded). PMO Status Snapshot must show historical status with current owner. Deploy controller/model/view updates together; no migrations. Run tests only in a configured test Redmine root and perform the installed-plugin verification above.

- Owner-change audit availability: on Tickets and Returns, verify the link/count is visible with both zero and nonzero changes. Returns audit, pagination and Back must retain tab=returns, date and owner selection. Drill-down headers must provide an audit link. Every PMO report navigation must link to the Ticket Owner Performance audit, whose period and query filters remain explicit. Expand a zero-change PMO audit to see an empty-state message. Deploy the new _owner_change_note.html.erb partial with controller/shared-header/shared-tabs/view changes. Initial filters-only and Planned pages remain without scans.

- Leaderboards: deploy _leaderboard.html.erb and performance_leaderboard.js with controller/model/helper/view/CSS changes; publish assets and hard-refresh. Select multiple owners in Tickets and Returns: check comparison table, Leaderboard, then team heading/order. Verify five monthly point totals per owner on Tickets and raw Returns ratios with Merge Conflict; selected owners with no output show zero points, while no open tickets shows ratio N/A/gaps. Sum individual counts/points against team totals; compute team return ratio from combined counts. Check same owner colors across tabs, hover and table counts, legend hide/show with keyboard, all-lines-hidden state, many selected owners, narrow screens, current-owner reassignment and field/issue visibility. Single-owner/initial/Planned/drill-down pages must omit the Leaderboard. Measure runtime/memory; run Ruby tests only in test Redmine.

- Leaderboard target lines: configure two selected owners with monthly point targets 160/200. Check distinct same-color dashed owner targets, legend/table values, and scales including both targets. Hide/show one owner: actual points and their target must toggle together. Test equal targets, a private/missing/invalid target, and a valid target belonging to another owner; never expose hidden values or draw unavailable as zero. Returns must show common 10% and 50% dashed lines, including with zero ratios or all owner lines hidden; verify ratios over 100% still fit. Shared thresholds must not get owner-specific colors. Deploy updated controller/partial/JS/CSS and hard-refresh.

- Unique targets supersede same-color per-owner target lines: with targets 160/70/160 verify exactly two thin gray dashed lines, with labels and hover text listing the owners sharing each. Hide one 160 owner: 160 stays; hide both: 160 disappears; restore either: it returns. Keep the unrelated 70 line correct. Check bold Monthly Delivered Complexity Points title, small inline parenthetical legend values, wrapped long names, unavailable targets and mobile layout. Returns 10%/50% thresholds stay unchanged. Publish updated JS and CSS together with the partial and hard-refresh.

- Leaderboard axis check: approximately 211 points should use 0/100/200/300; approximately 112.5% returns should use 0/25/50/75/100/125%. Confirm actual and reference-line positions align with labels, high future data or targets expand the scale, empty Returns data still includes 10%/50% thresholds, and other trend scales remain unchanged.


## Performance Live Time verification

Deploy the Time model, working_calendar library, controller/helper/settings changes, Time views/partials and CSS together with init.rb. Restart Redmine, publish plugin assets using the host's existing process and hard-refresh. No migration or automatic custom-field creation is required. Periodic Time must remain Planned.

1. Configure working weekdays, daily hours, dated holidays, optional existing numeric User weekly-hours field and separate estimate/SV thresholds in Administration → Plugins → PMO Dashboard → Configure. Test invalid/empty weekdays, impossible dates, nonfinite/out-of-range hours and invalid field mappings. Existing installations use Monday–Friday/eight-hour defaults. Private/missing User values must fall back without disclosure.
2. Live Time initial navigation must show filters without scanning issues/history/entries. Apply preserves owner/date across tabs and audit/drill-down links, including inactive-owner saved reports and descendant project scope. Verify issue/owner-field visibility with the actual installed plugin set.
3. Compare Time Total Open with Tickets/Returns for identical filters. Check New/On-Hold/closed exclusions and Ongoing inclusion. Confirm working-day ages at 0/15/16/30/31/60/61, weekends, holidays, missing/future starts and no pause/reopening reset. Age-eligible buckets must sum to their displayed denominator; excluded starts remain in full open totals. Urgent/Immediate priority subset and Immediate list use Ticket Owner.
4. Check Start 5 October 2026, Due 16 October, report 13 October under Monday–Friday/no holidays: 10 total working days, 7 elapsed, 70% planned; age is 6 working days (Start Date zero). Same-day start is eligible. Due day gives 100%. Due <= Start and zero-working-day windows are excluded. Check missing dates/estimates, restricted time permissions, early entries and linked fix reasons.
5. Compare direct entries across authors, parent/child issues, backdated records, future work dates and invalid negative hours. Main cards show visible totals; paired balance/SV comparisons must use identical contributor sets. 380 planned / 475 actual gives -25% SV. Test neutral zero, SV at -10% (red), estimate balance at -10% (within allowance/warning) and just beyond -10% (red), plus changed thresholds.
6. Productivity for an October report must show May–September individual monthly ratios, not averages. Compare completed/reopened/Archived tickets at each month-end, current owner reassignment, current/hidden/missing weights, zero hours, missing completion and private entries. Include work logged before the delivery month; exclude entries with work dates after that month-end. Check contributor/exclusion links, monthly context, sorting/grouping/pagination/back and full-set native Issues handoff.
7. Verify desktop/narrow-screen cards, donuts, table coverage, tooltips, comparison bars, trend gaps and focus labels. Measure request time/peak memory before and after; bounded batches do not establish acceptable server performance by themselves. Recheck Tickets, Returns, ticket page, My page, Issues, saved queries, numeric Return Count sorting/filtering and selected-column CSV on the installed plugins.
8. Run the full plugin suite only from a configured test Redmine root: bundle exec rake redmine:plugins:test NAME=redmine_ticket_journey RAILS_ENV=test. Local Ruby and a host test Redmine are unavailable; new Ruby tests are not locally executed. Existing JavaScript navigation/leaderboard tests pass.

- Performance drill-down new tabs: deploy the shared helper plus updated header/owner-change/productivity partials. Check numeric/card/distribution/comparison/exclusion links on Tickets, Returns and Time open a new browser tab with the same date/owners, including explicit productivity month context. Owner-change audit links behave the same. Tooltips announce the new tab. Dashboard selection/scroll remains intact; sorting, pagination, filters and section navigation stay in their current tab. In the new drill-down tab, Back to Performance must use its normal dashboard URL without jumping browser history. Ctrl/Cmd-click and middle-click remain native browser behavior. Nine local JavaScript tests pass; full Redmine rendering/browser verification is pending.

## V10HA acceptance preview - historical Age, baseline and QA review

Deploy the controller, services, views, models, routes, settings and migrations
together. From the configured Redmine root, use the existing plugin migration
procedure for migrations **008** (award baselines) and **009** (V10HA QA reviews)
before serving the updated preview. Restart Redmine using the existing host
procedure. No new custom fields or Return Count storage are required.

- In the plugin settings enter exactly the three verified active Redmine user IDs
  for Ali, Hadi and Hoda (leave blank to disable all baseline writes). Assign
  Manage V10HA award baselines only to authorized users. Assign Review V10HA
  award QA flags to authorized reviewers. Do not grant these roles automatically.
- Verify confidentiality, scope and issue/CF57/time visibility, stale evidence and
  revision checks, rejection of exclusions, and legacy report isolation on a test
  Redmine host. Verify historical contributor IDs, all Age ledger totals, direct
  gate resets and HTML/CSV parity against independently reconciled October and
  November samples. Inspect latency and memory on a representative dataset.
- Keep V10HA an acceptance preview. Baselines and QA dispositions do not authorize
  an official award. Verified factual corrections, frozen Hadi proposal/Ali
  approval and effective policy activation are still pending. Never run tests
  against production data.

V10HA Pending diagnostics follow-up: no additional migrations or permission
grants. Verify #10638 (status ID 16 in July 2025, Archived in May 2026) no longer
blocks November Age when outside the cohort; audit its status/journals in the
Age ledger if relevant to the selected endpoint owner. Verify a missing status
at RED and in a measured final tenure still blocks, including a prior-owner
boundary and future changes. Compare administrator and restricted-viewer
results on test data with all-visible, genuinely hidden, future-created and
CF57-unavailable candidate issues. Project-level coverage flags must not
reveal restricted issue IDs, counts, subjects, owners or journals. Verify CSV
and HTML coverage/evidence parity and the four-return gate. No production
data changes or automatic access grants are required.

D2 follow-up: no migration or configuration change. Verify #14760 against
the user-confirmed history: CF57 assignment journal 153218 (10 November 2026
10:18:50 UTC), scheduling journal 153219 (52 seconds later), work journal
153254, progress journal 153360 and completion journal 153632 (12 November).
Expected net Age is 2 calendar days, with zero On-Hold deduction. Verify the
same-day rule, ledger/CSV journal evidence and the negative cases (next-day,
after-work, cancelled, hold-crossing and prior-owner scheduling) on test data.
No historical source edits; existing V01HA and Periodic behavior is unchanged.

V10HA Efficiency coverage follow-up: no migration or permission changes.
Compare the same roster/month with an authorized full-visibility viewer and a
restricted reviewer against the exact Efficiency contributor IDs. Include
hidden entries on an unfinished expected ticket, other-owner/other-ticket and
outside-month entries, no visible entries, missing project permissions and
complete visibility despite restrictive role settings. Verify incomplete scope
clears both original/adjusted Efficiency rates/points and prevents a comparison
rank, retains independent known eligibility failures, and provides the
developer-specific coverage diagnostic in HTML/CSV without hidden time-entry
IDs, hours, counts or details. Confirm complete visibility reproduces standard
Periodic Time's paired rate. Keep testing on non-production Redmine data.
