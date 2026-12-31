# Reporting rules

## Live scan candidate and owner discovery (performance only)

Standard Live reports keep current CF 57 attribution for every snapshot and
trend month. The picker starts with active project members; visibility-checked
discovery retains nonmember candidates and explicitly requested inactive owners
but need not load issues that cannot change the picker or requested-link check.
For metric requests, discovery still intersects the original broad owner/history
scope. Calculation candidates are current selected owners plus journal owner
matches within the existing five-completed-month audit window where the audit
is shown. All existing visibility checks, exact event selection, history loading,
dates, statuses, weights and due-date rules remain authoritative. Audit-only
tickets are excluded from ticket-based time loading, not from the audit itself.
The separate project-wide booked-user trend is unchanged and still includes
visible linked tickets regardless of current owner. Ad-Hoc uses its prior scan.
No new fields, indexes, permissions or settings. See deployment verification.

## Periodic scan candidate prefilter (performance only)

The default-enabled standard Periodic SQL prefilter preserves current Ticket Owner
(CF 57) attribution and includes nonmember discovery candidates, explicitly
requested inactive owners, and for Time every ticket with a selected user's
visible period time entry (including zero/invalid hours). The existing
visible project/issue/tracker/RED scope and per-ticket field visibility/Ruby
selection remain authoritative. No RSD creation-date restriction, current
status restriction, global inactive-owner exclusion, changed journal cutoff
or metric formula is introduced. Ad-Hoc and award scope are unchanged; the
separate Live optimization is documented above.
The optimized path falls back to the full scan for overridden native field
readers. See [deployment and parity checks](deployment.md).

## Developer of the Month V10HA acceptance preview (approved handover, 31 Dec 2026)

Hadi approved all DOM-01–DOM-12 decisions in the V01HA implementation
handover for the V10HA award. The V10HA acceptance preview is available
locally: select **V10HA (acceptance preview)** in the confidential award report.
It uses fixed 40/30/20/10 weights, Delivery target 100% and minimum
93%, Quality target 100% and minimum 60%, Efficiency target 1.50 and minimum
1.00 CW/h, and the Age target/limit of 10/20 days. No additional workload or
overall minimum is applied. Legacy settings, decisions and default V01HA report
behavior are preserved. The independent non-waivable Quality eligibility gate
counts distinct Expected Done tickets with at least four qualifying return
incidents through RED, including prior months. Verified breaches fail even
when another score is unavailable; zero requires verified cohort coverage.
The preview shows raw Quality, legacy repeat alerts and direct same-gate
pass/reset evidence (ambiguous transitions remain unknown). Authorized V10HA
reviewers may accept or reopen a flag against an evidence fingerprint; no
exclusion or eligibility waiver is permitted. Legacy decisions are isolated.
Periodic Efficiency uses the published paired rate; permission gaps and
invalid denominators remain pending. Delivery uses a recorded developer-specific
versioned baseline if available, or the provisional reconstructed Periodic
denominator otherwise. Net Ticket Age reconstructs historical CF57/status/due
at completion or RED, includes Periodic Total Actual Done and eligible historical
Pending, excludes On-Hold at RED, establishes a supported opening in final
tenure and deducts only clipped, merged On-Hold calendar intervals. Incomplete
or unmatched census/unsupported opening evidence stays Pending; no DTC fallback.
Complete scores may be ranked and a provisional leader shown; official approval
is not available.

V10HA evaluates continuous raw status-ID replay before checking historical
status definitions. An unknown ID on a ticket verified outside the monthly
Age cohort is an audited exclusion, not a blocking exception. Unknown IDs at
RED or in the relevant final-owner history through the endpoint remain Pending;
unknown IDs before that tenure or after the endpoint do not reset or invalidate
the measured opening. Journal ID discontinuities remain unresolved. No deleted
status is recreated, mapped speculatively, or edited. Scope coverage compares
all candidate issue IDs (authorized award projects, trackers, creation through
RED) with the current viewer's native Issue.visible relation in SQL. A limited
role alone is not a failure if the actual scope is fully visible. Missing issue
or CF57 coverage blocks certification; only authorized project-level diagnosis,
not hidden issue identifiers, counts, or details, is displayed. Check visible
Quality contributor IDs and return evidence separately in Review & Resolve and
CSV. Existing Periodic populations and V01HA behavior are unchanged.

D2 contemporaneous planning: in addition to an explicit due-date commitment
at ownership assignment (or at creation with that owner), a separate due-date
commitment on the same report-local calendar day can corroborate the opening.
It must be within the final uninterrupted CF57 tenure, before the first verified
work transition and without an intervening work/On-Hold boundary before the
commitment. The commitment must remain scheduled until the work transition;
later work and progress must still be evidenced. The opening remains the
ownership assignment/creation, not the scheduling event. Retain the separate
scheduling journal and work/progress journals in the ledger and CSV. Next-day,
retrospective, cancelled, prior-owner and unverified external planning evidence
do not qualify automatically. No ticket-specific overrides.

V10HA Efficiency visibility safeguard: compare actual time-entry membership
with the viewer's native TimeEntry.visible relation using the exact Periodic
Efficiency paired expected ticket IDs (including unfinished expected work),
developer user ID and inclusive spent_on reporting month. A visible subtotal
or zero visible entries is not evidence of complete effort. SQL verifies
existence of a coverage gap without fetching hidden IDs, hours, counts or
details. If issue/CF57 coverage, time-project permission, source scope or actual
time-entry visibility is incomplete, Efficiency actual and points are Pending;
no eligibility breach or pass is inferred from a partial rate. Visible source
hours may remain for diagnosis only and are explicitly labelled partial. The
CSV records EfficiencyTimeCoverage and EfficiencyTimeCoverageReason; its
OwnerHours column remains a visible-source subtotal, not a verified total when
coverage is incomplete. Review & Resolve links to the non-waivable coverage
diagnostic. No change to the published paired Efficiency formula, V01HA or
ordinary Periodic reports, and no access grants.

The remaining approved implementation rules and release gates are tracked in
[V10HA implementation status](developer-award-v10ha-implementation.md).
The first effective reporting month will be the first full calendar month after
acceptance testing; it must be recorded in a versioned policy before activation.
No official decision is saved by this preview.

## Developer of the Month (V01HA, provisional)

This native Performance report is separate from regular Live, Periodic and
Ad-Hoc reporting. It accepts an explicit developer roster and one completed
calendar month in Redmine's reporting timezone. The existing batched Periodic
scan enriches the same authorized rows for Tickets, Returns and Time, skipping
unneeded trend and Work/Rework scans. The award only needs period owner hours
on selected current owners' tickets. It skips time on unrelated tickets, lifetime
cost and activity mix, while retaining verified lifetime ownership evidence
for DTC. Regular Periodic Time is unchanged. No custom fields or counters are added.

Scoring is defined in `TicketJourney::DeveloperAward`: Delivery (40%) is
completed expected CW / expected CW; Quality (30%) is raw First Time Pass /
Completed Expected Tickets; Efficiency (20%) is published Periodic CW/h / 1.50;
Ticket Age (10%) is 10 / average Last Owner DTC in calendar days. Multiply each
ratio by 100, cap at 100, multiply by its weight, then sum without intermediate
rounding. Same-day measured DTC zero scores 100. Empty/invalid denominators and
missing expected weights, paired efficiency coverage or duration history make
the corresponding points pending, while known raw values remain visible.
Defaults for inclusive eligibility are 60%, 70%, 1.00 CW/h and at most 20 days.
Award settings are independently configurable, weights must total 100, and an
optional minimum completed expected ticket count or overall score defaults to
disabled (zero). Insufficient configured volume is pending; a verified redline
or overall minimum breach makes the candidate ineligible even if other inputs
are pending. Rank complete totals at source precision, breaking ties by higher
Quality; exact ties share rank. Only passing owners may lead, and unresolved
ties or pending eligible results hold provisional selection. Delivery/Quality
90% targets are attainment references, not scoring divisors.

QA flags use the selected completed-expected cohort and existing full return
history through RED: >=3 incidents or >=2 accumulated consecutive repeats are
flagged; >=4 incidents or >=3 repeats escalate. The existing repeat definition
is not a resettable streak. Raw Quality includes all qualifying returns including
merge conflicts. Review & Resolve lists missing expected CW, excluded efficiency
pairs, missing Last Owner DTC and threshold QA flags, with visible ticket links
and reasons. Management decisions require the separate opt-in
`manage_developer_award_decisions` permission in addition to award viewing and
source access. Decisions are append-only per report project, completed month,
current owner, criterion and ticket, with reviewer, timestamp and mandatory
reason; the latest decision is used only while the ticket remains a current
problem in that cohort. Reopen reinstates the original treatment. Accepting a
Quality flag retains the original ticket in Quality and resolves the review;
excluding it removes both numerator and denominator contribution from Quality
only. Delivery excludes a missing-CW ticket from both expected and completed
populations for the award only; the optional minimum completed volume uses the
adjusted Delivery completed count. Efficiency/DTC missing rows already lack a
numeric contribution; explicit exclusion resolves only their coverage check.
An empty/zero denominator or no measured DTC stays pending. Project-scope gaps
cannot be waived, and time permission gaps block Efficiency/Ticket Age decisions.
Outstanding QA escalations hold the provisional leader until resolved. Ordinary
reviews are displayed without blocking calculation. Original and adjusted
criteria/totals, exclusion IDs, and visible decision history are retained in the
report and CSV. No existing QA correction, ticket journal or Return Count is
altered. The approved period baseline and official decision remain future work.
Because current
due/owner/weight/status and settings govern historical reruns, every award result
is explicitly provisional; the CSV export is a fresh read-only calculation with
inputs, settings, date and contributor IDs, not a locked or approved snapshot.
An approved frozen snapshot/approval workflow and optional Word export are future
work, pending confirmation. No MCP or external API is involved.

Confidential access requires the separate `view_developer_of_the_month` project
role permission on the selected report project plus the configured source
comparison/headline and relevant drill-down levels on Tickets, Returns and Time.
No existing role receives this permission automatically. As Hadi confirmed on
29 December 2026, the award and its source reports share the Dashboard-enabled
project population. A descendant need not separately grant the award permission
to contribute to an authorized parent award report, but still needs all
corresponding source permissions at the required/root levels. Directly opening
the descendant's award report requires its own confidential permission.
Native issue, custom-field and time visibility still apply. Direct HTML and CSV
requests share the same checks; source links appear only for authorized matching
project scope. Compare the award's authorized project IDs with each standard
Periodic source tab before scoring. When scopes differ, show the permitted raw
inputs as partial, hold the affected criterion's points and the leader, and
expose the scope difference in HTML and CSV. Do not grant role permissions or
change source calculations automatically. Normal Redmine administrator behavior
remains intact.

## Ad-Hoc Report

Ad-Hoc requires **View Ad-Hoc Report** on the selected project and on each
contributing subproject. Existing tab and drill-down grants also apply.
The upgrade grants the new permission to the Project Manager role.

The Ad-Hoc Report has Tickets, Returns, Time, and QA / Testers sections. From
defaults to the first day of the month and To defaults to today. A blank From
runs the Live Snapshot at To. A filled From runs the Periodic Report through To.
Dates, applied filters, and owner/tester selections carry across sections.
Additional Redmine IssueQuery filters intersect the corresponding report's
visible ticket scope using native filter semantics. Status defaults to Any.
Ad-Hoc Tickets includes all visible trackers by default in both the Live
Snapshot and the Periodic Report. An applied Tracker filter narrows that scope.
Status Any includes all visible statuses in both Ad-Hoc Tickets modes, including
Archived, Ongoing and On-Hold. Explicit Status filters use current ticket values.
The Matching Tickets link shows the filtered population. Open, due, expected and
completed metrics still apply their date, workflow and workload rules. Standard
dashboards retain their existing tracker and status scopes.
The same filters apply to charts and drill-downs, including the independent
Live Time logged-hours trend and the QA Task Feedback section. Detail column
and grouping options affect only the displayed list.

## Shared dashboard project scope and Performance role access

All native PMO and Performance report modes (including the award) use the same
base project scope: the selected project and its visible descendants at any
depth with the **Dashboard** module (`ticket_journey`) enabled. Closed projects
and their entire branches are omitted, even when a descendant is Active.
A module-disabled project is excluded individually; an enabled descendant
under a disabled but open parent remains eligible. This applies to historical
dates, selectors, totals, drill-downs and exports. Native issue and time-entry
visibility still apply. Explicit PMO saved/report filters may narrow this
population; they cannot widen it. The ordinary Redmine Issues list is unchanged.

Live and Periodic have independent role permissions. Ad-Hoc has its own
permission for either date mode. QA / Testers also requires its own permission
across all modes. The required mode and QA permissions apply to the selected
project and contributing subprojects. Developer of the Month has its own grant.

Each Performance tab has independent Levels 1–3 in Redmine's project
role permissions. Checking a higher level initially selects the lower levels,
which admins can then clear individually. The Detail Levels catalog sets the required
level for each registered report section and drill-down. Live, Periodic and
Ad-Hoc use the same policy for equivalent content. Direct drill-down requests,
including the handoff to the Issues list, require access to that drill-down.
Native Issues access continues to use Redmine permissions. Report results use
visible projects where the viewer has every tab level granted on the
report project, so opening a parent report cannot grant extra detail on a child.
QA scoring corrections additionally require the separate correction permission.

## QA pilot

Live uses visible open tickets at the selected date, with Feedback and Final Check
in the QA team queue. Periodic uses tickets with recorded completion in the period
and completed status at its end. Technical QA covers Bug, Change Request /
Improvement, and Feature in the report's visible project scope. Tested CW uses
usable current visible weights once per ticket for the team
and once per ticket, tester and role for gate verdicts. Status-change actors,
not current Ticket Owner, determine gate attribution.

The tester filter lists active users with a current Redmine QA or QA-L2 role in
the selected visible project hierarchy. With a selection, verdicts and false
passes follow the gate actor, Bug credit follows the Bug creator, escapes
follow the source closure actor, and testing hours follow the booked user.
Selected-tester totals count each ticket once. The default full team view
keeps other historical actors and pending attribution visible.

Only a same-journal or explicitly assigned historical False QA Pass reason on
a return from Review, Ready to Merge
or Final Check can deduct the ticket's CW from the preceding Feedback-to-
Review actor. Each pass can be charged once. Missing or hidden reasons remain
pending. The review table links to visible history and may show the last known
reason on an earlier return for context. Earlier reasons do not affect scoring
for a later return. A Bug with visible current Detected By = QA credits its creator its CW.
A visible current Bug Source of Test Escape separately deducts twice the Bug CW
from the Final Check actor who closed the uniquely related visible source before
the Bug was created. Missing weights and unclear escape sources stay in review.

Hadi confirmed that every new transition into Returned on a tracker/project
where the existing Return Reason (CF 66) is enabled requires an explicitly
selected reason, irrespective of source status or Dashboard module access.
The issue edit form clears its selection on entry to Returned, not the stored
value, and requires fresh confirmation. Native API and bulk updates must
explicitly submit the editable field with the status change. The same reason
may be selected again: if Redmine would omit an unchanged field detail, the
plugin records the same old and new value in the new status journal. Existing
field visibility and workflow permissions still apply. Normal edits while
Returned, leaving Returned, and pre-existing history are unchanged. No new
custom field or counter is introduced by the new-return workflow; legacy
current-value reporting and the standard Return Count continue using their
existing rules. Previously missing QA reasons remain pending unless an
authorized reviewer assigns a reason as described below. Implementation and
host verification are described in deployment.

### Historical return reason assignments (provisional, awaiting Hadi's review)

PMO Ticket Details lists each visible transition into Returned for tickets with
the visible applicable Return Reason field, with its date, source status,
returner, original same-journal reason or assigned reason, and a link to the
original journal. It is an incident history, not a replacement for the native
qualifying Return Count. The QA False Test Pass review also offers assignment
and revision on relevant historical incidents without an original reason.

The opt-in **Assign historical return reasons** role permission is checked on
both report and ticket projects, along with issue, journal and field visibility
and the corresponding PMO or QA access. Use only the existing CF 66 choices.
An explanation is mandatory. An append-only assignment records the original
status journal-detail ID, issue ID, assigning user, timestamp, chosen reason and
explanation. A different subsequent assignment creates a revision; an original
same-journal reason always wins and cannot be edited through this feature.
Original journals, current CF 66 values, and native return/repeat counts are
never changed. No automatic historical backfill or new custom field is added.

The latest visible assignment supplies the reason for that exact original
incident, including historical reruns through its original return date. QA
reason distribution and False QA Pass attribution, plus standard Live/Periodic
Returns reason/merge classification and trends, consume it. A non-False-QA-Pass
assignment resolves the QA review without a penalty; it remains visible for
audit and revision. Existing QA scoring corrections are independent. Raw
return counts, Developer of the Month raw Quality and legacy current-field
PMO reason aggregates are unchanged. Unassigned historical incidents continue
to follow their existing report-specific missing/reconstructed reason rules.
These retrospective scoring choices are provisional until business review.

Corrections exclude or reinstate individual return events and retain every
decision, actor, timestamp and reason. The latest decision applies to historical
reruns too. The original issue journal and other reports remain intact.
The False Test Pass review shows its Corrections column only if a visible row
has a correction action or visible correction history; missing/hidden reasons
do not enable a correction action.
Visible direct Test / QA / Feedback entries count as Work through the first
recorded return date, inclusive. Later work dates count as Rework.

The QA dashboard places Open Work or Closed Tickets, Test Workflow, Test Score,
Time, and the multi-tester comparison above the expandable details. A tester
selection limits the report to visible projects where the selected users have
a QA role. QA comes from Feedback and QA-L2 from Final Check. The project
workflow table uses the latest recorded verdict per ticket and gate across
those projects. Tester comparisons use each recorded actor. A gate
that none of the selected testers holds displays N/A for verdicts. Both QA
queues cover Feedback and Final Check at the report cutoff, including carry-in.
The queue groups each ticket once by its Redmine Assigned To value at cutoff.
The assignee gets a named row when listed in Tester Comparison. Tested by Other Roles
covers all remaining assigned tickets, including assignments outside the
filter. Unassigned covers blank assignments. Queued tickets are outside the
Periodic completion metrics. The due-soon subset uses the current due date
from the report date through three calendar days later.

Calendar duration measures recorded gate entry to verdict, or to the report
cutoff while still waiting, using elapsed calendar days. A missing recorded
entry leaves duration unavailable. Periodic trends group tickets by completion
interval. QA score adds the signed components once: Bugs Found × +1,
False Passes × −1, and Test Escapes × −2. Processed
CW/h pairs usable weight with a recorded gate verdict and positive visible
testing hours booked by the same tester on the ticket. A ticket's weight counts
once per tester and once in the pooled team result. Team rates divide pooled
weight by pooled matching hours. Logged totals include visible testing hours
through the report cutoff, including earlier work on the closed ticket cohort.

Task Feedback reports only time for Task (Business Jobs) in the same project
scope. It uses open tasks in Live and tasks completed in the period in
Periodic. Average calendar duration uses each task's latest recorded Feedback
visit, through the cutoff if still waiting. Logged hours use visible direct
Test / QA / Feedback entries through the cutoff across all contributors in
those projects, including managers. Tasks are grouped by Assigned To at the
cutoff into Listed Testers, Other Assignees, and Unassigned. Total hours sum
the groups and total duration averages all measured tasks. Tasks do not
contribute to technical QA workflow, scoring, queue, or trends.

## Time Work / Rework

Live uses the existing open-ticket population as of the report date. Periodic
uses qualifying completions in the selected period, including Other Done.
Both use visible direct hours by work date through the cutoff and group by
current Ticket Owner. Owner-booked hours include entries credited to that owner
on the same tickets. Multi-owner trends use the five completed calendar months
before the report month, with Live open snapshots or Periodic completion cohorts
and hours through each month-end.

The single-owner Periodic breakdown splits visible completed-ticket hours into
hours booked to the owner during the period, hours booked to the owner before
the period, and other contributors’ hours through the report end date. The
owner’s in-period portion also contributes to Owner Hours Logged in the Report
Period, which covers the owner's visible in-period hours across scoped tickets.
The report reconciles this metric by splitting its entries between the completed
ticket set and all other in-scope tickets.

Each qualifying Return Count event captures the statuses previously reached on
that ticket. Later hours in one of those statuses count as rework. First visits
after the return count as work. New and To-Do map to Plan/Design. In Progress and
Review map to Development. Feedback, Ready to Merge, Final Check and Done map to
Test. Returned and other unmapped statuses are Unclassified. Dates spanning
different classifications use the saved activity when it matches exactly one
classification and no qualifying return occurred during that work date.
On a return date, a recognized activity can establish the phase for otherwise
unresolved hours. Planning / Ideation entries use Plan/Design and Internal
Communication / Meeting entries use Communication. Workflow history determines
Work / Rework for these activities. Hours with a known phase but ambiguous work
type contribute to the phase total and remain pending
Work / Rework classification. The expandable review shows the saved activity
and any hours still pending a phase.
Rework percentage divides rework hours by classified work plus rework hours.
Visible totals and both averages include pending hours. The single-owner Periodic
table displays classified and pending hours separately and labels the ticket and
CW denominators. Permission gaps suppress averages and percentages. Hours per
CW requires usable weights on the whole population.

## Live Time individual-owner leaderboard trends

Three charts appear after Developer Comparison and before Combined Results (also
available for a single owner). They use the same five completed calendar months
as the existing Time productivity chart, excluding the report month. For example,
an October 2026 report plots May–September 2026. Each chart has an independent
selectable owner legend, stable selection colors, accessible point tooltips and
an expandable values/coverage table. Missing values leave gaps; toggling a line
does not change calculations or other charts. These charts do not assign ranks.

1. Average Weekly Logged Time: all visible direct time entries booked by each
   selected user on visible linked tickets in the selected project hierarchy,
   regardless of current Ticket Owner, tracker or ticket status. Unlinked entries
   and outside projects are excluded. Each monthly point is month work-date hours
   / (calendar days in that month / 7). This calendar-week-equivalent denominator
   includes zero-log weeks and prorates the month boundary; it is not an average
   over only weeks with entries or a weekly-resolution series. No time permission
   in any scoped project gives N/A; otherwise visible hours may be partial and the
   page discloses excluded projects and time-entry visibility limitations.
2. Delivered Complexity per Logged Hour: existing Time productivity formula,
   separately for each current owner. Tickets must satisfy existing delivery
   tracker/status scope, be Done / Closed at month-end with latest completion in
   that month. Sum usable current weights / all contributors' visible direct
   lifetime ticket hours through month-end, including pre-month effort. Weight or
   time gaps exclude both numerator and denominator with coverage counts. Zero
   denominator is N/A. It does not use owner-only logged hours or the 90% share.
3. Average Owner Spent Time on Open Tickets: at each month-end, sum visible direct
   lifetime hours booked by the current owner on their own open tickets through
   that date / their distinct open-ticket count. Existing Live tracker/open scope
   applies (New/On-Hold/closed excluded, Ongoing included). Zero-hour open tickets
   stay in the denominator. No open tickets or any contributing ticket with no
   time-view permission gives N/A rather than silently averaging a subset.

The individual and combined Live Time productivity charts include a collapsed
activity comparison. It keeps the delivered ticket set and weights, and counts
visible hours in the selected activity types from every contributor on those
tickets. All activities are selected by default and reproduce the main charts.
A selection with zero hours shows N/A.

Current owner/weight policies and historical status reconstruction stay in force.
Time entries use booked user, not entry creator, and spent_on, not created_on.
Weekly logs are independently queried across all scoped tickets; the two ticket
metrics reuse the existing owner-candidate batch snapshots/history. Owner hours
are grouped by work date in the existing bounded owner-time query, preserving the
Area 3 owner-only section. Only five aggregate points per selected owner persist
beyond each batch. No settings, fields, counters or migrations are added. Initial
navigation and drill-downs do not load these charts. Implemented locally; Ruby,
full host requests, source-data, visuals and query-cost verification pending.

## Live Time multi-owner comparison labels

Visible Logged Time on Open Tickets uses only the existing open population
(including Ongoing), excluding Archived hours. Its sorting uses the same hours.
Area 3 retains its separate open + Archived spent reconciliation. Active Tickets
to Calculate SV shows a single eligible-contributor count, not a count/open ratio.
The header tooltip defines active as the existing open scope excluding Ongoing,
and explains estimate/time/schedule eligibility. The SV header explains the
paired all-contributor formula, sign, zero denominator and combined team hours.
Implemented locally; runtime and deployed verification pending.

## Live Ticket Owner Time comparison

A separate section below Live Time Area 3 compares current Ticket Owner hours
with a configurable share of PM estimates. Only visible direct entries booked by
each ticket's own current owner through the report date count; entry creator is
irrelevant. Other contributors, and selected users' entries on other owners'
tickets, do not count. This is not total personal effort. Reassignment moves
attribution to the new current owner and uses that user's entries only.

Live Ticket Owner PM Estimate Share (%) defaults to 90, accepts finite 0–100,
and applies to current estimates even for past dates. It is separate from the
Development activity ratio and delivery target. Owner estimate and scheduled
planned effort both multiply PM values by the share. Actual owner hours are not
scaled. The same active eligibility, paired balance/SV populations, calendar and
permission rules as Area 3 apply. Zero planned effort gives N/A SV. Ongoing and
Archived owner hours appear only in spent reconciliation. No entries means zero
when time is visible; unavailable time remains unavailable. The section has no
drill-down links that could misleadingly display all-contributor hours.

One additional batch-bounded visible-time aggregate by ticket/booked-user supplies
this section; no stored counters, fields or migrations. Initial navigation still
does not scan. Implemented locally; host/runtime, source-data and deployed visual
verification remain pending.

## Live Time Area 3 — active comparisons and spent breakdown

Active means the existing Live open population excluding Ongoing. PM estimate,
Estimate Balance and SV use active tickets only, retaining paired estimate/time
and schedule eligibility. Their drill-downs use the same sets. Total Visible
Spent Time now reconciles active open + Ongoing open + Archived tickets at the
report date, with separate category hours. All use current owner, visible direct
lifetime entries through the selected date and existing tracker/project scope.
Done, New and On-Hold remain outside this total. Empty categories show zero;
categories with tickets but no time permission show unavailable. Partially visible
hours remain labelled visible, with permission gaps disclosed. Archived is included
only in spent totals, never active comparisons. Bars show active SV-contributor
actual spent, planned effort, then PM estimate; the SV card shows actual before
planned. Implemented locally; runtime and deployed verification pending.

## Live Returns — Return Types

An initially collapsed Return Types table follows the leaderboard, before Combined
Results. It reuses the exact Live open-ticket population, current-owner attribution
and qualifying return events through the selected date. Owner rows and team Total
show Open Tickets, distinct Returned Tickets, Return Rate (returned / open × 100;
N/A for no open tickets), R1–R5 incidents, Total Returns and Top Reason. R1–R5 map
to shared C1–C5 stages: Feedback, Review, Ready to Merge, Final Check and Done /
Closed transitioning into Returned, preserving tracker-family rules. Each has a
tooltip. Merge incidents remain included. Top Reason counts incidents and shows
all ties; missing/hidden reasons are labelled Reason unavailable. Rework Time is
omitted. No additional history scan or stored counters. Implemented locally;
runtime and deployed visual verification pending.

## V5 Part 4 answers — 2026-10-28

The last six answers are applied locally. The authoritative current definitions
are in [Periodic Time](periodic-time-spec.md); older dated notes below describe
previous states. Targets now default to 7/3 calendar days and tentative 90% effort
share, preserving explicit overrides. Development classification uses existing
activities named Development. Ongoing paid hours are separate and Ongoing is
excluded from aging calculations across the audited reports. No workflow editing
restriction or automatic archive/replacement is introduced.

## Periodic individual-owner legend — 2026-10-28

Tickets and Complexity Weight individual-owner charts now use a selectable owner
legend on the right, below the chart on narrow screens. Each owner toggles both
Expected and Completed from Expectation lines and point links together. All owners
start visible. The breakdown table, totals, contributor sets and calculations are
unchanged. This is a display control, not a report filter or ranking.

## Part 3 Time review — 2026-10-28

Supplied answers confirm calendar creation-to-completion DTC, all-contributor
ticket cost through RED versus personal work-date hours, booked-user attribution,
paired full-portfolio efficiency/A−P, Extra/Unplanned separation, selected project
and child-project scope, and N/A/zero treatment. See [the Time spec](periodic-time-spec.md)
for the current rule reference. Trend communication was requested rather than
explicitly approving new monthly dashboards: retained windows now have plain
date explanations/examples on this same page, with owner charts collapsed.

Time activity/user donuts and tracker/package-owner/logged-user observations are
implemented locally. Development activity IDs are optional explicit settings,
default empty; all activity shares remain visible but development ratios are N/A
until mapped. The 90% working estimate is context, not a silently set target.
Current estimates and user share settings are not rewritten from observed ratios.

Archived and On-Hold/Ongoing personal hours are now retained in total/daily logged
hours, with separate reconciliation categories and no delivery/efficiency credit.
All-contributor expected-package and archived-ticket activity/user scopes are
separate from selected-user hours and must not be added together. Archive/replace
on necessary owner change is an operating policy, not an automated editing rule.
No custom fields, counters, native events or migrations are introduced. Ruby,
deployed data/visual/request verification and measured performance remain pending.

## Part 2 confirmations — 2026-10-28

The supplied answers confirm full return history through RED (including before
RSD), within-period completion-cohort trends, and non-Merge incidents divided by
ALL tickets with at least one return. See [the Returns specification](periodic-returns-spec.md)
for the current authority; this supersedes legacy non-Merge percentage/all-open
denominator and Returns-provisional statements below. Applied to Live, Periodic
Expected Done, Total Done, owner/team comparisons and trends. Merge-only tickets
stay in the denominator; unknown reasons make only the non-Merge average unavailable.

The user approved N/A as not applicable for no returned tickets (0/0), while
counts stay 0. A known non-Merge zero numerator with returned tickets gives 0.
Live consecutive distributions use open tickets at the selected date; Periodic
uses completed expected cohorts for lagging comparison. Part 1 exclusions and
current-field rules stay in force. Archived/on-hold period-history audits include
later-reactivated tickets. Only Time-specific definitions remain provisional.
Implemented locally, with full runtime/deployed verification pending.

## Hadi Part 1 confirmations — 2026-10-28

The Q&A Part 1 document and follow-up answers supplied by the user confirm the
Tickets business definitions. See [the Tickets specification](periodic-tickets-spec.md)
for the authoritative current rules. They supersede prior provisional assignment,
hotfix fallback, RED-only exclusions and reopening statements below. Implemented
locally; deployment/source-data verification remains pending.

Use latest recorded To-Do for the current owner's tenure, required hotfix due dates
on/before RED, current status exclusions, and Done at RED AND now for delivery.
Reopening after RED invalidates delivery while currently reopened. Extraordinary
lists show recorded owner/due changes, repeated To-Do and reopenings, including
later changes. Missing dates/history are flagged, never assumed. Scheduled due-date
commitments remain independent of missing To-Do. Current due/owner/weight policies
remain unchanged. In-period exclusion explanations and new-work drill-downs reuse
exact sets. Other Done has separate per-owner Extra/Unplanned assessment; logged
Other Work remains a distinct unfinished-or-finished time measure.

Returns and Time inherit the corrected Tickets populations; their own formulas,
targets and event windows remain provisional. Their native events are not reset.
PMO Ticket Owner Performance now uses due < RSD and pre-RSD opening status, due
within RSD–RED for new commitment, inclusive RSD-day delivery and current closed
delivery checks. Its other mappings and end-debt rules are retained.

## Periodic Time — provisional implementation, 2026-10-28

The user authorized the Time recommendations pending Hadi. All three Periodic
sections are now implemented provisionally; older Time Planned statements below
are superseded. See [the Time specification](periodic-time-spec.md) for the single
business-rule reference. Time reuses exact Tickets packages; current owner/due/
estimate/weight/priority remain authoritative. Personal hours follow booked user
`TimeEntry.user_id`, not entry creator or current Ticket Owner. Ticket cost is
visible direct lifetime hours through RED; personal hours use RSD–RED work dates.

Eight metrics, optional blank targets/share, owner/team comparisons, reconciliation,
completion/work-date trends and audited contributor lists are implemented locally.
Paired comparisons disclose exclusions. Unfinished expected effort remains in
reconciliation and the paired efficiency denominator. Extra Work is per owner
with nonempty fully completed expectation and no RED debt; team Extra/Unplanned
stay separate. CW/h uses A−P provisionally. Permission/missing-data gaps are N/A.
Initial navigation remains scan-free. Ruby, deployed requests/layout and measured
performance remain unverified; Hadi has not confirmed the provisional choices.

## Periodic Returns and revised Live metric — 2026-10-28

User-authorized suggestions/corrections are implemented locally; see
[the Returns specification](periodic-returns-spec.md). Periodic Returns is now
provisional rather than Planned. Periodic Time remains Planned. Primary population
is the exact Periodic Tickets Completed from Expectation set; secondary population
is Total Actual Done. Return/repeat events reuse existing shared rules. Provisional
timing counts full recorded history through RED, including before RSD. Weekly
completion cohorts (monthly for >120-day ranges) partition the final expected-done
population; they do not independently rebuild expectations or use cumulative ratios.

Return Ticket Metric is incidents divided by tickets with >=1 return, a numeric
average (8/5 = 1.6), not a percentage. Zero returned tickets gives N/A with explicit
population/zero-incident context. Return buckets are 0/1/2/3/>=4; repeat buckets
are 1/2/>=3 and use only tickets with at least one repeat as denominator. Merge
Conflict stays included. Team counts aggregate before dividing. Shared current
owner/visibility/period eligibility and native Return Count rules are unchanged.

Live's primary cards/comparison/five monthly snapshots/owner leaderboard now use
returned open tickets as denominator. Its all-open distribution population is
unchanged, including Ongoing; the old 10%/50% thresholds and percentage units no
longer apply. Existing non-Merge incidents/all-open tickets remains separately
labelled as a legacy percentage pending Hadi's review, not plotted on the numeric
metric axis. Unknown reasons still make it unavailable. The shared classifier now
recognizes the server's `Merge / Integration Conflict` spelling too, correcting
audit flags/legacy exclusion without changing raw incident counts.

These newer rules supersede older denominator/threshold/Planned statements below.
Runtime, deployed visuals, installed-plugin requests and measured memory/latency
remain unverified. Hadi's confirmation of provisional defaults is still pending.

## Periodic Tickets — provisional implementation, 2026-10-27

The user authorized implementation of the recommendations while awaiting Hadi.
See [the calculation and layout specification](periodic-tickets-spec.md) for
the implemented provisional defaults. This supersedes older statements that
Periodic Tickets is Planned or has no date-range inputs. Periodic Returns/Time
remain Planned. Current-owner/current-due-date/current-weight policies remain
authoritative. Runtime and deployed verification are pending.

Periodic Tickets Debt at RED is user-confirmed as unfinished tickets from the
expectation package; Still Open Now is its currently open subset. Existing PMO
open-and-due-by-RED debt is unchanged. The remaining rules are provisional, not
Hadi-confirmed: full RSD–RED inclusivity, opening snapshot immediately before
RSD, beginning debt then current Immediate/Hot Fix with in-period recorded owner
assignment then scheduled tasks due within the period. Earlier-assigned tasks
due in the period are included. Missing assignment history is disclosed with no
creation-date fallback. Archived/Ongoing/On-Hold at RED remove tickets from the
entire package. Actual delivery requires recorded in-period completion and
Done / Closed at RED. Missing completion evidence remains unresolved in debt
for expected tickets and is linked for review. Other Done never improves expected
completion or its deviation; team sums and aggregate percentages are distinct
from Live monthly averages. Cards, charts and drill-downs reuse exact sets in
TicketJourneyPeriodicTickets. Initial navigation remains scan-free. No fields,
counters, settings, migrations or changes to Live calculations are added.

Reviewed against code and conversation on 2026-10-13. **Implemented** means present in code, not necessarily server-verified. See [known issues](known-issues.md) for evidence and differences requiring confirmation.

## Current Ticket Owner policy — Hadi confirmed, implemented locally

The current stored Ticket Owner (#57) is authoritative for all dates in Performance Tickets/Returns, cards, trends, drill-downs, and PMO Ticket Owner Performance commitments (A/B/C), beginning debt at RSD, delivery, end debt at RED, activity, returns and rework. PMO Status Snapshot also uses current Ticket Owner. Reassignment moves historical attribution to the new current owner; a blank current owner stays unassigned and never falls back to a prior owner. This supersedes every older historical-owner/commitment-owner/event-owner rule in this document. Status, completion dates, period boundaries, current due dates/weights and visibility rules remain unchanged. Native journals/time entries and their authors are never rewritten.

PMO ticket activity and visible logged/rework time for a ticket are attributed to its current owner regardless of who authored the journal or logged the entry; recorded users remain intact. Current role and locked-user filters still apply. Performance owner discovery now reads current visible owner values without owner-history queries. Candidate scans retain history matches only to preserve the owner-change audit's previous-owner coverage; exact report contributors are filtered by current owner.

Owner changes are always accessible: Performance Tickets and Returns show their five-month audit link/count even at zero; drill-down headers link to it. PMO Ticket Owner Performance always shows an expandable report-period ticket/change list, with an explicit zero state, and every PMO report navigation includes a link to that audit under its report-period filters. Both exclude initial assignments from no owner, include reassignments/removals, count each ticket once, and apply issue/owner-field visibility. Previous/new names in these audits describe the recorded changes, while report attribution uses current owners. Tests updated but not run without local Ruby/host Redmine; full deployed report, installed-plugin compatibility, rendering and performance checks remain pending.

## Historical reporting and due dates — implemented

Performance Open Tickets weight cards show missing-weight counts and usable-ticket coverage when incomplete. Each count links to the missing-weight tickets in that exact open/status group; hidden, missing and nonpositive weights remain excluded from sums. Ongoing status at the report date requires no complexity weight and is excluded from all Performance missing-weight counts/lists, while remaining in open totals. A clickable Ongoing count beside Stopped shows that open subset. Existing usable recorded Ongoing weights still contribute to Section 1 sums; weight percentages use only usable recorded weights across the open population. Implemented locally; deployed rendering remains to be verified.

- Team Performance reconstructs status/owner history, completion events, returns, and dated activity. It is not an immutable snapshot of every field.
- Beginning debt A: created by and open at report start (RSD), with **current due date on/before RSD**; snapshot is RSD end of day.
- New commitment B: current due date after RSD through report end (RED), excluding tickets already closed at RSD. C is the distinct union of A and B.
- End debt I: open at RED end of day, current due date on/before RED. I1 is now paid; I2 remains open at generation time. I is debt that existed at RED, not just today's remaining debt.
- H/H+ count qualifying closures from RSD+1 through RED, still closed at RED. T is their distinct total. Activity D/E/F covers RSD through RED. Preserve these different date boundaries.
- All commitment, activity, return, delivery and debt attribution uses current Ticket Owner, per the policy above; role membership is current.
- Blank current due dates remain missing. Current deadline edits can change past report results. Filters select the report population; historical reconstruction does not override that selection.

## Carry-over — implemented

Within the selected sprint's related scope: **current ticket due date < sprint start date**. Equal dates are not carry-over; missing due date or sprint start cannot qualify. Original Sprint is reference only. Completed work can count as carry-over; Technical Debt includes unfinished carry-over. Remaining Current Scope includes missing-date tickets, also flagged separately.

## Returns — implemented

- The legacy PMO report labelled “Consecutive Returns” means **cumulative lifetime returns**, across qualifying stages/reasons; the new Performance Returns dashboard has a separate same-stage-repeat metric below. Progress and completion never reset it.
- Each recorded transition into explicit `Returned` counts once: Feedback C1, Review C2, Ready to Merge C3, Final Check C4, Done / Closed C5. `Returned → In Progress` adds nothing; direct backward moves without Returned do not qualify.
- Technical trackers use C1–C5; Task / Task (Business Jobs) uses C1/C4/C5. Customer Support/container families have none; unmapped trackers fall back to technical. Current tracker/status mappings determine classification.
- Minimum is **inclusive**, default 3; use X+1 for more than X. Filters/saved queries select tickets; counts use their full recorded history regardless of date filters, with no top-N cutoff.
- The separate report table/audit reuse journals: no separate database table or backfill. Native read-only Return Count supports standard query columns, numeric filters/sorting, and selected-column CSV. Other plugins' custom lists may need integration.
- Team Performance R1–R5 counts **period events**, not lifetime totals. Its loop classifies source stages without the lifetime counter's family restriction.

## Complexity points — implemented

Use **current Complexity Weight (field 70)**, once per distinct ticket per metric. Returns never multiply points. Committed Points follows C; Completed Points follows T including Other Done. Summary rows A1–C, D–F, H–I also carry points. Totals use distinct ticket sets, not repeated row sums.

Points link to contributors; missing/nonpositive/nonfinite weights add no points and appear separately. Parsing uses decimal-comma normalization and Ruby `to_f`, not strict validation. The screenshot's 5/8/13/21 restriction is not enforced by this plugin.

Done Activities Points measures tickets worked on, not necessarily completed work. End-of-Report Status separates Completed Tickets (H/H+/T) from End-of-Period Debt (I1/I2/I), with independent totals. Current weight edits can change past report points.

## Tickets Time Report — implemented; server verification pending

Above the journey-family sections, one row per distinct filtered ticket, with Issue/Subject plus standard columns selected in Options. Dev. Estimate uses the visible current Ticket Owner Estimation (#56); PM Estimate uses current Redmine Estimated time. Estimates are positive finite hours; missing, zero, negative, or malformed estimates show unavailable.

Time Spent sums lifetime direct time entries through `TimeEntry.visible(User.current)`; issue date filters do not filter entry dates. Parent rows exclude child-ticket rollups. The activity dropdown changes only activity hours, defaults to All activities, and includes project-configured activities plus those found in visible entries. Unknown selections fall back to All activities with a warning. Selection survives report parameter links and the separate Time CSV export.

Spent / PM Estimate is a percentage. The total ratio is summed spent hours divided by summed PM estimates **only for tickets with positive PM estimates and permission to view time**, not an average of row percentages. Other hours still contribute to the displayed Time Spent total; the exclusion count explains the difference. No time-view permission shows unavailable, not zero. With permission, no visible entries means zero. Other visibility restrictions may yield partial totals; all hours are explicitly labelled visible.

Totals sum each numeric column over distinct tickets. CSV includes selected standard columns, selected activity in its header, totals, and exclusion/missing-value notes. UI tooltips explain fields, ratio examples, time scope, and permissions. Estimates are current, not historical snapshots. No schema changes.

The section starts expanded with all details. Collapse hides its body; Compact view hides selected standard fields and both estimates, retaining Issue, Subject, Time Spent, ratio, and activity hours. CSV always includes all columns. Estimates are light blue, logged time light green, activity hours light amber; ratios above 100% are amber and above 150% red (150% itself remains amber). Unavailable values are muted; totals stay shaded and bold. These display controls/colors await server visual verification.

A single Export dropdown in the page header offers Ticket Journey CSV (journey durations/returns) and Tickets Time CSV (estimates/logged hours/activity/totals). The time section has no separate export button. Time CSV was an assistant suggestion approved by the user, not an explicit requirement from Hadi. This export layout awaits server visual verification.

## Performance Results — Tickets (implemented; provisional rules, server verification pending)

- Only currently active Redmine users appear in the Performance owner selector, both initially and after running a report. Existing report/drill-down links for inactive owners remain usable under normal project, issue and field permissions. Explicit owners are resolved from visible in-scope ticket history independently of the dropdown; an inactive owner report is labelled above the metrics without adding an inactive dropdown option. This does not change ticket ownership history or other PMO reports.

- Memory optimization: report execution scans visible in-scope issues created by the report date in batches of 100, excluding issue descriptions. It loads only scalar status changes and post-report owner changes, without journal notes or unrelated details. Query caching is disabled for the scan; only selected-owner snapshot hashes and distinct owner IDs survive batches. Drill-down records load only for the selected 100-row page. Calculation/date/visibility rules remain the same; selected-owner result memory still grows with that owner's ticket count. Server memory validation is pending.

- Initial menu navigation loads member owner choices from visible projects in the selected hierarchy only, without scanning issues or journals. Apply (an explicit owner selection) runs the report; report/drill-down URLs retaining owner/date still calculate directly. Calculated results discover additional historical owners from visible tickets. This loading optimization awaits server timing verification.

- Separate project menu and permission under Dashboard. One or multiple selected owners, selected project plus visible descendants outside closed branches at any depth, visible projects/issues only. The current project hierarchy applies even for past report dates; unrelated projects are excluded. Dashboard metrics, owner choices, monthly delivery and drill-downs share this scope; each ticket counts once and employee targets are not multiplied. Drill-downs show the current Project. Included trackers: Bug, Change Request / Improvement, Feature, Task (Business Jobs). Section 1 includes non-closed statuses except New and On-Hold, based on status at the selected report date; Pending and Ongoing remain included. User Story and containers are excluded pending clarification.
- Status and owner are reconstructed at report-date end of day by reversing later journal changes. Missing history falls back to current values; recorded blank owners stay blank. Current due dates and visible current weights (#70) are preserved. Hidden Ticket Owner (#57) fields exclude issues from this report.
- Open groups partition the total: Not Overdue (including missing due dates), overdue started, overdue untouched. Due date equal to report date is not overdue. Due Soon covers today through +2 calendar days. Hadi-confirmed rule: Started means the ticket is In Progress at the report date or recorded status history establishes it was In Progress on/before that date (including a transition out of In Progress). Not Touched is the absence of that evidence. Later stages, comments and logged time do not substitute for In Progress. Future starts do not affect earlier reports; earlier starts before reassignment still count. Stopped is a secondary count of open Pending tickets only at the report date, with its own drill-down under Total Open Tickets. It overlaps the existing three groups and adds no extra tickets or weight.
- Section 2 excludes Archived and Ongoing tickets based on reconstructed status at the report date from both delivery ratios, monthly contributors and corresponding drill-downs. Section 1 still includes open Ongoing tickets. Due population has current due date on/before report date, including older backlog, after these exclusions. Done numerator is the subset in Done / Closed at report date. Archived/reopened work does not qualify. Each ticket counts once; no due date excludes tickets from both ratios. Zero denominators show N/A.
- Monthly averages now use the same three completed calendar months before the selected report date’s month: e.g. 15 October 2026 means 1 July–30 September 2026. Count distinct tickets still Done / Closed at the report date whose latest recorded completion is within that inclusive window; ownership is still at the report date. Divide ticket count and current usable complexity weight by 3, including zero-delivery months. Account creation, ticket Start dates, and former manual Day 0 settings do not affect the window. Missing completion dates exclude tickets with a note. Existing Archived/Ongoing/reopened exclusions and current field visibility remain. Combined monthly actuals are per-owner means: three-month combined totals ÷ 3 ÷ number of distinct selected owners, including owners with zero deliveries. Monthly targets are arithmetic means of all selected owners’ current usable targets. A missing/hidden/invalid/nonpositive target for any owner makes only that metric’s target/deviation unavailable; never average a subset silently. Contributor lists retain every qualifying ticket. Implemented on user approval; server verification pending.
- Targets use selected numeric User custom fields and current positive finite values. Non-admins see only public fields. No fields or target values are created automatically. Hadi originally confirmed a shared 90% Delivery target; the 31 December handover supersedes its default with a 93% Live Delivery Minimum Threshold, with no Extra Tasks adjustment. The existing plugin setting (`performance_delivery_target`) accepts finite numbers from 0 through 100 (browser and server validation) and applies to both Done Tickets / Due Tickets and Done Weight / Due Weight. Missing/invalid values fall back to 93%; explicit stored values remain unchanged until an authorized settings update. The current setting also applies to past report dates; actual ratios are unchanged. Multiple-owner monthly targets use per-owner arithmetic means; tolerance-based pass/fail remains deferred. Below-target monthly deviation is red; at/above target is green.
- Missing/hidden/nonpositive/nonfinite weights contribute no weight and are reported in notes. Monthly target fields and web behavior require setup/verification; see [setup](performance-setup.md) and [Hadi questions](performance-hadi-questions.md).

Performance drill-downs reuse the exact calculation sets for open groups, Due Soon, data-quality counts, due/done populations and monthly contributors. They run under the existing Performance permission and current issue/field visibility. Owner/date and back/pagination links retain the report context; 100 rows per page with whole-set totals. Status/owner are historical, subject/tracker/due date/weight current. Requests recalculate data, so intervening edits or permission changes can change the set. Missing weights are displayed as unavailable, never exposed from hidden fields. Implemented locally; drill-down web verification pending.

## Future work

Performance uses two navigation levels inside the blue header, above the title and filters: Live Dashboard (default) / Periodic Report, then Tickets (default) / Returns / Time, under the existing project menu and permission. Live Dashboard means a selected As of Date snapshot, not automatic refresh. Periodic Report is a Planned category for every section; it retains owner/date context but has no period calculations or From/To inputs yet. Live Tickets, Returns and Time are implemented locally; Periodic sections remain Planned. See the Time rules below. Planned categories have with shared date/owner controls and context-preserving tab links. Planned categories do not run ticket/history/target calculations or show metrics. Their selector uses active visible-project members; retained owner IDs outside that lightweight list show a generic ID label without resolving unrelated user names. Tickets still validates report ownership normally. No new metrics, periodic date-window decisions, Trends tab, or Periodic Report calculations are included. Periodic From/To dates will be introduced with its implementation. Navigation is implemented locally; server verification pending.

Automated return alarms, notifications, and alarm KPI cards are deferred; no implementation is claimed.

## Performance drill-down ordering
Drill-downs default to one ungrouped list. Options select the report columns (Ticket is mandatory) and optional grouping by current Project/Tracker or historical Owner/Status; default columns remain the original nine fields. Optional Priority, PM Estimate (native Estimated time), and lifetime visible direct Time Spent are current values; Title / Subject is the existing Subject field. Spent hours are aggregated only for the displayed page when selected, through native time-entry visibility, without child rollups or an as-of cutoff. No time-view permission shows Unavailable; permitted users with no visible entries see 0. These three optional fields are display-only, not sortable headings. Groups, when selected, are alphabetical (project ID breaks same-name project ties); whole-group counts/weights cover all pages. Open/due/stopped lists default to due date ascending, delivered lists to completion descending, and data-quality lists to ID ascending. ID, subject, historical status, current due date/weight and completion date headings toggle direction. Missing values remain last; ties use ID ascending. Grouping/sorting precede 100-row pagination. Option/sort changes reset the page; pagination and sorting preserve chosen columns/grouping, owner, date and metric. Only compact metadata is retained; full issues remain page-only. An optional Open matching tickets in Issues link passes the full matching ID set, removes the native open-only status default, and displays current values with standard Redmine query controls. It does not turn native fields into historical snapshots. Implemented locally; server verification pending.

## Developer comparison and aggregated charts
The first report section is an expanded-by-default native collapsible table matching Hadi's Tickets/Complexity Weight column groups, with owner rows and a bold Total row, plus Stopped/Due Soon subsets. Headings sort owner rows; the total stays last. One or multiple owners can be selected; duplicates are removed. One batched history scan retains selected-owner rows; table totals and combined charts use the same sets. Row numbers drill down to that owner, while Total/chart links preserve all selected owners through sorting, pagination and return navigation. Owners with no matching tickets can show zero when they are active members of the visible project hierarchy. Inactive users remain absent from selection, but saved links to inactive owners found on visible tickets work. Single-owner monthly metrics use the last three completed calendar months. Multi-owner monthly actuals and targets both use per-owner means; missing targets are explained per metric. Implemented locally; runtime and server verification pending.

## Performance scan optimization
SQL candidates include current Ticket Owner matches or ownership history mentioning selected owners; exact as-of ownership is still reconstructed before counting. Safe drill-down due-date prefilters use current due dates, preserving existing rules; current status is never used to prefilter historical status. The full dashboard dropdown discovers owners with post-cutoff ownership changes only, without reading status history. Drill-down owner discovery is limited to selected-owner candidates, and skips comparison-row calculation and monthly target lookups. Standard Redmine field visibility uses a batch read of only fields 57/70 plus native field availability/visible_by? checks; overridden issue-level field visibility methods take the original full-value path. Batches remain 100 and uncached, with no new database/index or counter changes. Logs include owner-discovery duration and candidate scan count/duration for before/after measurement. Implemented locally; server timings and runtime tests pending.

## Open-ticket exclusions (Hadi’s latest feedback)
New and On-Hold are excluded from Section 1 at the selected As of Date. Apply this shared population to owner comparison counts/weights, combined donut/breakdowns, Due Soon, open missing-due-date totals, and their drill-downs. Stopped is Pending only, remains an overlapping subset, and stays under Total Open Tickets. The three breakdowns still partition the open total. Current status must not prefilter historical results. Section 2 cumulative delivery, monthly metrics, and all-ticket missing-weight data quality retain separate existing rules; do not remove excluded open statuses globally from calculation input. This supersedes earlier inclusion of New/On-Hold and On-Hold in Stopped. Implemented locally; Ruby tests updated but unrun; server verification pending.

## Performance Results — Returns (implemented; server verification pending)
Live Dashboard → Returns is implemented under the existing Performance permission. Date/owner picker, visibility, current project hierarchy/subprojects, tracker population and batched candidate scanning are shared with Tickets. Eligible tickets use the same open population as Tickets: open at the report date excluding New, On-Hold and closed statuses. Ongoing is included on Hadi's confirmation to keep both open totals and incident-ratio denominators consistent; it participates in buckets and return history normally. Historical owner/status are reconstructed at end of day; all incidents are attributed to the ticket's owner at that date, including earlier owners' incidents. Current tracker/stage mappings apply.

Total returns reuse TicketJourney::ReturnCount.events and existing family counter restrictions, stop at the selected date and deduplicate journal detail IDs. Native lifetime Return Count and legacy reports are unchanged. The separate accumulated consecutive count adds one whenever a qualifying event's source-stage counter matches the previous qualifying return event's source-stage counter. Intermediate workflow/progress/completion transitions do not reset it. Feedback/Feedback/Feedback plus Final Check/Final Check gives three accumulated repeats. It never resets and can accumulate across stages.

Return buckets are exactly 0, 1, 2, 3 and >=4 (approved label 3+). Repeat buckets are exactly 1, 2 and >=3 (approved label 2+); zero-repeat tickets are excluded from this distribution only. Denominators are respectively all eligible open tickets and eligible tickets with >=1 repeat. Counts partition their denominators. Ratios are total incidents/open tickets and known non-merge incidents/open tickets, expressed as percentages and allowed above 100%. Ordinary rounding to one decimal is used; the source example's 48/116 is 41.4%, not 42%.

Merge Conflict remains in both distributions and the raw ratio. It is excluded only from the adjusted ratio, with no two-week condition. Field 66 reason is reconstructed backward at each return, treating same-journal reason edits as effective for that event. Missing historical edits fall back to the available current value. Missing/hidden reasons are unknown: their incidents still count in totals/distributions, but make the adjusted ratio unavailable rather than treating them as non-merge. Known non-merge drill-down may then be a labelled partial list.

The page starts with an expanded collapsible owner-comparison table and bold Total row, then two combined donut/distribution tables and orange/red ratio cards. Comparison headings sort owners, and counts link to matching ticket sets. Audit drill-downs show historical status/owner and each dated return source, reason and repeat marker, with sorting/grouping and 100-ticket pagination. Full Issue records are loaded only for that page; status/owner/reason history is scalar and batch bounded. The initial no-selection Returns page runs no history scan. Periodic sections remain Planned; Live Time is implemented separately below. No stored counters, custom fields or migrations are added. Runtime tests and deployed layout/calculation verification remain pending.

Returns comparison table: Hadi's latest feedback replaces the last two columns with Total Return Incidents (integer) and Return Incidents / Open Tickets (percentage). Both include Merge Conflict and link to all qualifying incident contributors. The separate adjusted ratio card below retains its confirmed non-merge rule. Owner sorting and the Total row use the corresponding incident count and raw ratio.

Section 3 includes a line chart for the five completed calendar month-end snapshots preceding the selected As of Date's month (21 October means 31 May, 30 June, 31 July, 31 August, 30 September). Each point independently reconstructs eligible open status and selected-owner attribution at that month-end, including tickets since closed or reassigned. Its numerator counts all qualifying returns through that date for that snapshot's open population, not just incidents occurring within the month. Combined ratios divide combined incident counts by combined open-ticket counts, not average employee percentages. Both raw and non-merge ratios follow the existing reason-visibility/unknown rules; zero open tickets makes both unavailable. Missing points are gaps, not zeros; percentages may exceed 100%. Hover titles and an expandable table provide exact dates, percentages, numerators and denominators. The cards retain the selected date. Current visibility, project hierarchy and tracker mappings still apply; this is not immutable historical field/permission storage.

The trend reuses the dashboard's batched candidate scan, loads owner history back to the earliest month-end, parses return events at most once per candidate and retains five aggregate hashes rather than monthly ticket sets. It performs five additional snapshot reconstructions per candidate in memory; no extra full database scans or client chart library are added. Initial filters-only navigation, drill-downs, Tickets and Planned tabs skip trend work. Code and regression tests are implemented locally; runtime, deployed appearance and timing verification remain pending.

Section 3 ratio cards share color thresholds on unrounded values: green below 10%, orange from 10% through 50% inclusive, red above 50%, neutral gray for unavailable ratios. Each card uses a pale background and darker matching percentage. A shared text/color legend explains boundaries and rounding. This supersedes fixed orange/red card backgrounds; calculations and trend series colors are unchanged.

## Tickets delivery ratio trend — implemented locally
Tickets Section 2 is followed by a five-point trend over the same completed month ends as Returns. Each point independently reconstructs selected-owner attribution and status; Archived and Ongoing are excluded using shared delivery rules. All current due dates through that month-end form the denominator; Done / Closed forms the numerator. Count and visible current complexity-weight ratios use combined totals, never averages of employee percentages. Missing/nonpositive/hidden weight contributes zero weight while the ticket still counts. Zero due tickets/usable weight makes the respective point unavailable and leaves a gap. Current due-date/weight edits can change past values; existing monthly output averages are unchanged. The axis is 0%-100%, with the current configured shared delivery target shown as a horizontal line. Hover/focus descriptions and an expandable monthly table give numerators and denominators.
The trend reuses the existing batched candidate scan, requesting owner history from the earliest month-end. Five extra snapshots per candidate are computed in memory with only five aggregate hashes retained. Initial filters-only pages, drill-downs and Planned tabs skip it; no Returns event/reason scan is added to Tickets. No migrations, settings or chart libraries are required. Tests added; local Ruby/host Redmine are unavailable, and runtime, deployed visual/timing checks remain pending.

## Tickets monthly output trends — implemented locally
Below Section 2, the delivery-ratio chart is on the left and Monthly Delivery Trend on the right (stacked on narrow screens). The right panel has separate scales for tickets and complexity points. Each of five points shows actual delivery in that calendar month, not a rolling three-month average. At each month-end, a ticket must be Done / Closed with latest recorded completion within that month; Archived, Ongoing, reopened and missing-completion tickets are excluded using shared monthly eligibility. Due dates do not restrict monthly output. Current visible usable weights apply; zero/missing weight still permits ticket count. Ownership/status are reconstructed at each month-end.
Combined monthly totals divide by every distinct selected owner, including zero-delivery owners, to compare against current arithmetic-mean monthly targets. There is no division by 3 in the trend. A missing/hidden/invalid target disables only that metric's target line. Existing upper cards retain their three-month-average calculation using selected-report-date ownership/status; reopening or reassignment can make them differ from the latest three plotted points. Hover labels and the expandable table expose monthly totals, per-owner values and missing-completion counts. All output aggregates reuse the ratio trend's five snapshots; no extra snapshot or full history scan is added.

With multiple owners selected, both Monthly Delivery Trend charts also show each
owner’s actual delivery on the same scale as the team average. Each chart has
independent owner toggles. The team average and its available target remain
visible when individual lines are hidden. Individual series use the existing
monthly owner aggregates.

## Ownership changes during the trend period — implemented locally
Below Tickets and Returns trends, a clickable audit note always appears after running the report, including zero changes. It counts recorded Ticket Owner changes involving at least one selected owner during the five completed calendar months shown (October report: May 1 through September 30 inclusive). Each visible in-scope ticket counts once, even with multiple changes, regardless of current owner/status or whether it contributes delivery. Initial assignments from blank/no owner are excluded, including historical-ticket owner backfills. Reassignment between existing owners and removal of an existing owner remain included; no-op edits and changes entirely between unselected owners are excluded. The same project hierarchy, tracker, issue and Ticket Owner field visibility applies. Scalar owner history loads from just before the first month begins, sharing the existing batched candidate scan.
The owner_changes metric opens a dedicated audit under existing Performance authorization, sorted by latest change then ticket ID, with 100 tickets per page. It lists current subject and dated old/new owners with journal links. Page tickets are visibility-checked again, and owner names are resolved only for displayed changes. Date/selected owners and fast Back navigation are retained. The note is informational and does not alter delivery attribution or upper-card calculations. No stored tags, counters or new permissions are created. Ruby/runtime, deployed appearance, navigation and performance checks remain pending.

## Individual owner trend Leaderboards — implemented locally
When multiple distinct owners are selected, both Tickets and Returns insert Leaderboard — Individual Owner Trends immediately after the developer comparison table and before Combined Results for selected owners (team). No leaderboard is calculated or displayed for single-owner, initial filters-only, Planned or drill-down requests. Tickets plots each owner's actual delivered complexity weight in each of the same five completed calendar months, using existing completion/exclusion/current-owner/current-weight/visibility rules, with no division by owner count or by 3. Returns plots each owner's raw return incidents/open tickets at each month-end, including Merge Conflict. Zero open tickets produces a gap, not zero; percentages may exceed 100%. Team ratios remain calculated from combined counts, never means of owner percentages.
Owners receive distinct qualitative palette slots based on sorted selected IDs. Colors match across tabs and row sorting for the same owner selection; changing the selected set can reassign colors. Large selections beyond the 12-color palette use additional hues. Legend buttons hide/show lines with accessible pressed states; axes and the exact-values table stay unchanged. Hover/focus labels show owner, date, value and contributing counts. The expandable table lists all five months per owner, with return numerator/denominator or delivered tickets/points. No ranks or winner labels are assigned. Owner aggregates are added during the existing batched scan and reused snapshots/events; Returns parses events once per ticket. Retained extra state grows by five small aggregate hashes per selected owner. No extra issue/history scans, migrations, settings or chart libraries are added. JavaScript tests pass; Ruby tests and deployed visual/timing checks remain pending.

The Tickets leaderboard appends delivery from the first of the selected report
month through the report date, inclusive, with a thinner solid final segment. It reuses
the report-date ticket snapshot. The adjacent bars compare that delivery with
each owner's Live Open Tickets population as of the selected date. The due
subset uses the dashboard's delivery eligibility and current due dates through
the selected date. The chart sums usable visible weights and counts tickets
without usable weight. Owner toggles control trend lines.

Leaderboard reference lines: Tickets draws one thin neutral-gray dashed horizontal line per unique visible current monthly complexity-point target. Labels identify the value, and hover text identifies all owners sharing it. Legend entries show each owner's target in small muted parentheses, with unavailable values explicitly marked. Hiding an owner hides their actual series; a shared target remains while any associated owner is visible, disappears when all are hidden, and reappears on show. The exact-values table retains per-owner targets. Individual targets reuse existing visibility-checked lookups; combined team target validity rules are unchanged. Returns keeps shared 10%/50% thresholds independent of owner toggles. Plot scales include targets/thresholds; no new configuration or scans are added. This supersedes the earlier same-color per-owner target-line design.

Leaderboard axes use a tighter readable ceiling based on all plotted values and targets/thresholds. Example: 211 delivered points with target 160 uses 0-300 with 100-point ticks; a return peak of 112.5% uses 0%-125% with 25% ticks. Tick count adapts to the ceiling. Future values/targets expand the axis automatically; nothing is clipped at 300 or 125%. Other trend charts keep their existing scales.


## Performance Results — Time (implemented locally; server verification pending)

Based on Hadi's three rounds of Time Q&A and the user-approved configurable calendar. The existing Performance permission, active owner picker/inactive saved links, visible project hierarchy, trackers and current Ticket Owner policy apply. Live Time is implemented; Periodic Time remains Planned. Initial navigation does not scan issues/history/time. Current owner, priority, Start Date, Due Date, PM Estimate and visible Complexity Weight apply even to past reports. Status is reconstructed at each snapshot. No User fields, tables, migrations or stored counters are created.

- Open population matches Tickets/Returns: non-closed at report date, excluding New/On-Hold, including Ongoing. Open owner age counts calendar days from the first recorded To Do in the current Ticket Owner's uninterrupted assignment through the report date. The same starting rule applies in Owner Workload, Priority / SLA Risk, the default Aging / SLA Risk view and important-bug risk. For closed tickets, Last Owner DTC ends at closure. Missing owner history gives N/A and does not enter age buckets or averages. Pauses count and Ongoing is excluded from age values. Live Time buckets are 0–15, 16–30, 31–60 and >60 calendar days. Priority uses the existing Urgent/Immediate name matching.
- For Live and Periodic Time, when a ticket was already in To Do at owner reassignment and the new owner lacks a recorded To Do in that tenure, the reassignment date supplies the owner start date only if full project time-entry visibility verifies no entries by the immediate previous owner on the ticket through As of Date or RED, respectively. This checks all work dates through the cutoff, including time before RSD and entries from unselected owners. Any previous-owner time entry or insufficient visibility prevents the fallback. Actual To Do events take precedence. Ticket Total DTC continues to use the first recorded ticket To Do. The owner date shown in the drill-down indicates when it came from reassignment.
- QA queue elapsed time, due-date debt age, selectable planning and end-to-end clocks, and Start/Due-based schedule variance measure distinct intervals and retain their respective date rules.
- Visible spent hours are direct TimeEntry.visible entries from all recorded authors, with spent_on <= snapshot date; parent rows do not include child rollups. Backdated entries created later can change historical reports. Negative and nonfinite aggregates are excluded. No time-view permission is unavailable, not zero. Authorized users with no visible entries see zero; private-entry visibility can still make totals partial. Native users/authors are never rewritten.
- Total PM Estimate sums current positive finite native Estimated time values. Top-level estimate and visible-spent totals retain their respective available populations. Estimate Balance uses only tickets with both usable estimate and time permission on both sides: estimate minus visible spent, divided by comparable estimate for its percentage. Coverage and comparable totals are disclosed. Positive means Remaining Estimate, not realized savings. Negative means overrun, zero is neutral. Exactly the configured overrun allowance remains within allowance (warning); exceeding it is red.
- **Ticket Effort Variance (%)** and **Owner Effort Variance (%)** use eligible active tickets with Start Date on or before the report date and Due Date on or after it. The Due Date must be after the Start Date, the schedule must contain a working day, the PM estimate must be positive and finite, and time must be viewable. Planned effort per ticket = estimate × inclusive elapsed working hours / inclusive scheduled working hours, capped at 0–100%. The full report day is included. Visible logged hours include early work on qualifying tickets. Overall variance = (summed planned − summed visible actual) / summed planned × 100. The owner card applies the configured owner share to planned effort and uses hours logged by the current owner on their own tickets. Zero planned total gives N/A. Contributor drill-downs show Start, Due, schedule elapsed, estimate, visible hours and planned effort. Overdue tickets remain in the cost and estimate totals.
- Effort variance displays Below / At / Above planned effort. Positive is green, exactly zero is neutral, a negative shortfall smaller than the configured warning threshold is amber, and reaching or exceeding it is red. Estimate allowance and the variance threshold use separate settings (default 10% each) and unrounded values.
- Working weekdays (default Monday–Friday), default hours/day (8), dated organization holidays and optional numeric User weekly-hours field mapping are configurable in plugin settings. Holidays support YYYY-MM-DD plus optional descriptions; duplicates count once. At least one weekday and finite daily hours >0 and <=24 are required. Per-owner weekly hours divide by configured weekdays; unavailable/private/invalid values or >24 daily hours use the default and disclose a fallback count. Private User values remain hidden. Constant owner daily hours cancel in the elapsed/window fraction and do not rescale PM Estimate. Current settings apply to historical reruns; no calendar history is stored.
- Delivered Complexity Weight / Total Direct Ticket Logged Hours is a separate five-completed-month trend. Each point reuses Tickets' month-end completion eligibility: still Done / Closed at that month-end, latest recorded completion in that calendar month, with shared Archived/Ongoing exclusions. Current owner/weight apply. The denominator is visible direct lifetime hours through that month-end for the same contributors, including work before the delivery month. Missing/unusable weight or unavailable time excludes both numerator and denominator; missing completion dates are separately disclosed. Sum points and hours across all selected owners before dividing. No owner-count or month-count division. Zero hours gives N/A/gaps; this is not open-ticket productivity or a rolling average. Values/coverage table links to monthly contributor/data-review lists. This Live extension was explicitly requested by Hadi; container assessment remains future work.
- **V02HA standard Live Time.** The Within deadline and Overdue columns are used for ticket totals and Ticket Owner Time. **Ticket Effort Variance %** and **Owner Effort Variance %** use only eligible active tickets within deadline. The planned-effort breakdown combines tickets with the same unrounded schedule elapsed fraction and links to per-ticket details. **Time Difference** and **Owner Time Difference** are spent minus estimate on comparable active tickets, including overdue, future-start and unusable-date tickets. Positive values are overruns. The configured allowance determines Within Estimate versus Above Estimate. Ongoing and Archived hours appear separately. Exactly zero variance is neutral, and a nonpositive planned total is N/A.
- **Deadline cutoff.** Standard Live uses As of Date and standard Periodic Tickets uses RED. If the cutoff is in the past, a ticket still open as of day-end with a due date on or before the cutoff is overdue. A past cutoff matching the Due Date gives 0 calendar days overdue. Tickets due today have until the end of today to close. The Live Time overdue rate uses all active tickets, including those without a Due Date. Periodic Tickets shows the overdue-at-RED population separately from expected-work debt. Ad-Hoc reports retain their prior terms and cutoff rules.
- Time detail lists use these exact sets, current issue/field visibility, sorting/grouping, 100-ticket pagination, native Issues handoff and shared Back navigation. Monthly productivity links retain the selected report date and explicit month-end snapshot. The five-month owner-change audit is available on Time. One uncached batched issue/history scan is reused; visible time aggregates are loaded by issue/work date within each 100-issue batch. Only compact selected-owner metadata and five monthly aggregates survive; time rows/history still add work and require measured server validation.

Implementation and tests are local. Ruby/Redmine runtime, installed-plugin compatibility, deployed rendering, calendar settings saves, historical calculations and request latency/peak memory are unverified. JavaScript navigation/leaderboard tests passed; see deployment checks for full validation.

Time display clarification: the user's supplied screenshot confirms the Live Time page renders, but does not independently validate ticket-level calculations. Estimate Balance explains visible logged hours on tickets with missing/invalid PM Estimate and links to the exact exclusion list. When no open ticket has usable owner To Do history, the age chart shows the full open ticket count and links to the age exclusions. Separate drill-downs distinguish open from priority-open scope.

Performance drill-down navigation: on user approval, Tickets/Returns/Time metric links (comparison counts, totals, card/chart links, exclusions, monthly productivity contributors and owner-change audits) now use standard target="_blank" links with rel="noopener" and an "Opens in a new tab" tooltip. Dashboard date/owner context stays in each URL. Filters, report tabs, sorting and pagination stay in their current browser tab. Back to Performance remains a normal dashboard link in newly opened tabs; existing history-based behavior remains for ordinary same-tab navigation. Implemented locally; 9 JavaScript navigation/leaderboard tests pass. Deployed browser and Ruby-render verification remain pending.
