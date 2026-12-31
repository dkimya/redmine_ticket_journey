# PMO Dashboard: PMO Report Metrics (draft)

Companion to [user-manual.md](user-manual.md), section 6.1.

> **Draft status.** Taken from the source at commit `0019d9b`. Not checked against the deployed server or its data. Items marked **⚠ Review** are listed in the [reviewer checklist](user-manual-review-checklist.md). Examples are fictional.

## Contents

1. [Rules for all PMO reports](#rules-for-all-pmo-reports)
2. [Executive Dashboards](#executive-dashboards)
3. [Project Control](#project-control)
4. [Sprint Delivery](#sprint-delivery)
5. [Team Performance](#team-performance)
6. [Rework Analysis](#rework-analysis)
7. [Bug Analysis](#bug-analysis)
8. [Planning Quality](#planning-quality)
9. [Time Utilization & Scope Control](#time-utilization--scope-control)
10. [Data Quality](#data-quality)

---

## Rules for all PMO reports

**Access.** One permission, **PMO Dashboard**, opens every report. Detail levels do not apply.

**Scope.** The selected project and its visible, open subprojects with the **Dashboard** module enabled. Only tickets you can see are included. A visible subproject counts even if your role there does not include **PMO Dashboard**.

> **⚠ Review (access):** PMO permission is checked on the project you open, not on each subproject. Whether that is the intended rule is not confirmed.

**Ticket Owner.** Results use the current **Ticket Owner**, also for past periods.

**Terms used below**

| Term | Meaning |
|---|---|
| Open | The ticket's status is not marked closed in Redmine |
| Stopped / Blocked | **Pending** or **On-Hold** |
| Overdue | Open and **Due Date** before today |
| Priority ticket | Priority name contains **Urgent** or **Immediate** |
| Important bug | **Bug Impact Rating** 3 or higher, or a priority ticket |
| Technical tickets | **Bug**, **Change Request / Improvement** (or **Change Request**), **Feature** |
| Cycle time | From the first **In Progress** to the final **Done / Closed** or **Archived**, without paused time |
| Owner age | Calendar days since the current owner's first **To-Do**. Without that history there is no age. |

**Default filters.** Most views start with their own ticket population. A **Status** or **Tracker** filter you set, or a saved query, replaces that part of the default, with these exceptions:

- **Status: open is ignored** in the Executive views, Sprint Delivery, Planning & Estimation, Release Readiness, Bug Control and Time Utilization. Select specific statuses instead.
- **Cycle Distribution** always uses closed tickets, whatever **Status** you set.
- **Bug Control** always uses the Bug tracker, unless you open a saved query.
- **Aging / SLA Risk** and **Priority / SLA Risk** show only Bugs when opened under **Bug Analysis**, unless you open a saved query.

To include every status, set **Status** to **any**. In a view with a default, removing the filter brings the default back.

| View | Default population |
|---|---|
| Executive Overview, Bug & Quality Risk, Technical Debt | All statuses; technical trackers (Bug only for Bug & Quality Risk) |
| Team Member Performance | Technical trackers; excludes **New**, **Archived**, **Ongoing**. The same filter applies to its sprint figures. |
| PMO Control | Active statuses: To-Do through Final Check, Returned, Pending, On-Hold |
| Sprint Delivery | All statuses; technical trackers and **User Story** |
| Planning & Estimation | All related sprint tickets; no default filter |
| Ticket Owner Performance | Bug, Change Request, Feature, Task, User Story; excludes **New**, **On-Hold**, **Ongoing**, **Archived** |
| QA & Returns, Cycle Distribution | Closed tickets |
| Project Health, Current Workload Distribution, Aging / SLA Risk, Priority / SLA Risk | Closed tickets are always left out |
| Consecutive Returns, Flow Report | All statuses |
| Release Readiness | All statuses; technical trackers |
| Bug Control | All statuses; Bug tracker |
| Ticket Quality & Data Discipline | Technical trackers; excludes **New**, **Done / Closed**, **Ongoing**, **Archived** |

> **⚠ Review:** Ticket Journey Report, Status Snapshot, Time Utilization and Ticket Original Sprint set no status default. Redmine is expected to apply **open tickets only**, which has not been checked on the server. All except Time Utilization can also start from your default saved query. Check the **Status** filter before reading totals.

> **⚠ Review:** The links between views pass on your current filters, so a view may not start with the default shown above. Check the filters every time you switch views. This still needs a browser check.

**Zero is not always "none".** Many PMO ratios show 0 when there is nothing to divide by. Check the count behind the percentage.

**Find the tickets.** Select a linked number or chart segment. Most open the Ticket Journey Report limited to those tickets.

---

## Executive Dashboards

**Executive Period** defaults to **Last Month**. A ticket is "completed in the period" when its Redmine closed date falls inside it. **Last 3 Months** runs from the same day three months ago through today.

> **⚠ Review:** Completion here depends on the closed date only. Whether a ticket that was closed and then reopened still counts has not been checked on the server.

### Executive Overview

| Metric | Calculation |
|---|---|
| **Whole Team Throughput** | Tickets completed in the period |
| **Bug Burn-down Rate** | Bugs closed ÷ bugs created in the period (0 if none created) |
| **Avg Ticket Closure Cycle** | Average cycle time of completed tickets; uses total journey time if cycle time is unavailable |
| **Avg Logged Time / Closed Ticket** | Hours dated in the period on completed tickets ÷ completed tickets |
| **Journey Rework Ratio** | Rework duration ÷ total journey duration of completed tickets. Elapsed time, not logged time. |
| **Work Logged Time** | Period hours on completed tickets that never returned |
| **Rework Logged Time** | Period hours on completed tickets that returned at least once, **all** their hours |
| **Rework Logged Ratio** | Rework Logged Time ÷ all period hours on completed tickets |
| **Technical Debt Count** | Tickets due on or before the period end and not closed then |

Also shown: closure cycle by tracker, bug created/resolved trend and debt by project.

> **Example.** Ten tickets are completed with 100 logged hours. Two of them had returns and carry 30 hours. **Rework Logged Ratio** is 30%, even if only 5 of those hours were spent fixing.

### Team Member Performance

| Metric | Calculation |
|---|---|
| **Team Members** | Owners appearing in any part of the report |
| **Team Throughput** | Tickets completed in the period |
| **Commitment Reliability** | Completed ÷ committed tickets of the selected sprint, by current status. The view's filter leaves out **New**, **Archived** and **Ongoing**, so it can differ from Sprint Delivery. |
| **Total Return Events** | All returns, over the life of tickets completed in the period |
| **Rework Burden** | Rework duration on those tickets |
| **Average Cycle Time** | Average cycle time of those tickets |
| **Average Spent Time** | Period hours on those tickets ÷ tickets |
| **Rework Spent Time** | Period hours on those with returns |
| **Open Workload** | Open tickets now |

The owner table adds spent time, stopped and overdue work.

### Bug & Quality Risk

| Metric | Calculation |
|---|---|
| **Bug Burn-down Rate** | As above |
| **Important Bugs Open** | Important bugs open at period end |
| **Avg Last Owner DTC · Important Bugs** | For important bugs closed in the period: days from the current owner's first To-Do to closure |
| **Avg Bug Impact Rating** | Average over bugs open at period end that have a rating |
| **Ending Bugs** | Bugs open at period end |
| **Escaped Bugs** | Bugs created in the period whose **Bug Source** contains "test escape", "coverage gap" or "requirement gap" |

Also: created vs resolved trend, important bugs by project/module, Bug Source histograms and important open and closed lists.

> **⚠ Review:** This "escaped" rule is broader than the Performance QA **Test Escape Bugs** rule.

### Technical Debt

Debt here means **past due and unfinished**, not sprint carry-over. Tickets without a due date never count. The sprint selector is context only.

| Metric | Calculation |
|---|---|
| **Technical Debt Count** | Due on or before period end, not closed at period end |
| Beginning debt | Same test applied at the end of the period **start** date |
| **New Debt** | Due date inside the period and not closed by the end of that date |
| **Resolved Debt** / **Debt Burn-down** | Tickets closed during the period, on or after their due date |
| **Reopened / Scope Change** | Difference left after Beginning + New − Resolved |
| **Debt Aging Risk** | Debt older than the average debt age. Age = period end − due date. |
| **Aged Debt 30d+** | Debt aged 30 days or more |
| **Missing Required Data** / **Stale Updates** | Data Quality rules applied to debt tickets |
| **Stopped / Blocked**, **Not Started** | Debt tickets in those statuses at period end |

Ongoing tickets are left out of age values only.

Two edge cases affect the movement figures. A ticket due on the start date can be in both Beginning and New debt. A ticket closed on its due date counts as resolved although it was never overdue. **Reopened / Scope Change** absorbs both.

> **⚠ Review:** The tooltips for **Stopped / Blocked**, **Overdue Sprint Work** and **Not Started** say "selected sprint tickets". They count debt tickets, and **Overdue Sprint Work** equals the whole debt count.

> **⚠ Review:** Debt here differs from Periodic Tickets **Debt at RSD** (different date test) and from PMO Control **Technical Debt** (sprint carry-over).

---

## Project Control

### PMO Control

A current snapshot. **Overall Health** is:

- **Risk** if any open priority ticket, overdue ticket, stopped ticket or at-risk release exists, or 30% or more of tickets miss required data;
- otherwise **Watch** if there is 60d+ aging, any missing data or any stale update;
- otherwise **Good**.

| Card | Calculation |
|---|---|
| **Sprint Status** | Current sprint completion: **On Track** ≥ 80%, **At Risk** ≥ 50%, else **Behind** |
| **Sprint Completion Rate** | Completed ÷ committed |
| **Carry-over (%)** | Committed tickets due before sprint start |
| **Technical Debt** | Unfinished carry-over tickets in the current sprint |
| **Blocked Tickets** | Stopped tickets in the aging data |
| **Critical Bugs Open** | Open important bugs; ignores your filters |
| **Return Rate (%)** | **Do not use.** See the warning below. |
| **High-Priority Delivery** | Completed ÷ all priority tickets in the current sprint |
| **Missing Required Fields** | Share of tickets in this view's filter, all trackers, missing at least one required field |
| **No Update (%)** | Share not updated within **No Update Threshold** (default 7 days) |

"Current sprint" is the open **Sprint** ticket with the latest start date. Sprint Delivery picks its default differently, so the two can show different sprints.

> **⚠ Review:** The sprint cards may change after you select **Apply** or return from another view. Once a filter is in the page address it also applies to the sprint, and the default active statuses leave out completed tickets. **Sprint Completion Rate** could then drop to 0% and **Sprint Status** to **Behind**. This needs a browser check. Until then, read sprint figures in **Sprint Delivery**.

> **⚠ Review:** **Blocked Tickets**, the overdue and stopped attention lists and part of **Overall Health** come from the Aging data with its default age option. Tickets that are Ongoing, or have no current-owner To-Do history, are left out, so these can be **undercounts**.
>
> The linked lists use different rules, so they may not match the number you select. For example, **Open tickets older than 60 days** counts owner age, but its link filters by the ticket's creation date.

**Open Technical Tickets Snapshot** groups open technical tickets by project: **Backlog** (New, To-Do), **Under Work** (In Progress, Returned), **Ongoing** (Feedback, Review, Ready to Merge, Final Check) and **Stopped**. Here "Ongoing" is **not** the Ongoing status. Tickets that do have the Ongoing status are in the total but in no group, so the groups can add up to less than the total.

**Cross-Project Risk Summary:** **Risk** if 30% or more miss data or anything is stopped; **Watch** if 20% or more are stale.

Also: attention lists for data, owners, priority tickets, releases and **Bug Health** (default period: last 14 days).

> **⚠ Review: do not use the Return Rate (%) card.** It shows 0% by default, because the default filter leaves out completed tickets. An error also shows as 0%. Changing the **Status** filter does not fix it: the card counts completed tickets that ever **left** Feedback, Review, Ready to Merge or Final Check, so normal progress counts as a return. It also misses returns made from Done / Closed.
>
> Use **Rework Analysis** → **QA & Returns** instead: set **Status** to closed, select **Apply**, and read **Return Rate** there.

### Project Health

Open tickets now, in four blocks.

| Block | Rows |
|---|---|
| Open Technical Tickets | **Backlog** (New only), **Under Work** (To-Do to Final Check), **Stopped**, **Ongoing** |
| Open Planned Tickets Health | Non-container tickets in active statuses: without owner, start date, due date, PM estimation |
| Open Tasks (Business Jobs) | To Do (New, To-Do), Under Work, Stopped, Ongoing |
| Open Milestones | To-Do, In-Progress, Stopped |

> **⚠ Review:** **Returned** is in none of the technical, task or milestone rows, and Ongoing milestones have no row either, so rows can add up to less than the total. To-Do counts as Under Work here but as Backlog on PMO Control.

### Release Readiness

Groups tickets by target version.

| Value | Meaning |
|---|---|
| **Assigned Tickets** / **Open Assigned** | All / open tickets with a target version |
| **Ready Versions** | Has tickets and none open |
| **At Risk Versions** | Open tickets, and the release date has passed or an open ticket is overdue |
| Amber | Open tickets and release due within 14 days |
| **Open Without Target** | Open tickets with no version |

### Aging / SLA Risk

Open tickets, excluding Ongoing, grouped by owner, tracker, status or priority into **0-7d, 8-14d, 15-30d, 31-60d, 60d+**. It also flags overdue, stopped, priority and missing-due-date tickets.

**Age Calculation** options:

| Option | Age counts from | Includes |
|---|---|---|
| **Current owner aging (owner To Do to today)** (default) | Current owner's first To-Do | Only tickets with that history |
| **Planning aging (created to first To-Do)** | Creation | Only tickets that never reached To-Do |
| **End-to-end aging (created to today)** | Creation | All |

> Tickets without a usable start are left out of **every** column, so **Total Open** can be lower than in other reports.

### Priority / SLA Risk

Open priority tickets: **Priority Open**, **Overdue**, **Stopped**, **Without Due Date**, **Oldest Age** (owner age), plus breakdowns by owner, impact rating and related page.

### Issue Detail

One ticket's journey. **Total Augmented Time** is time spent in repeated (rework) stages. **Cycle Total** and **Total Returns** summarise the journey. Use **History Detail** and **Return History** to verify any report value.

---

## Sprint Delivery

### Sprint Delivery view

**Sprint tickets** are tickets **related** to the selected ticket of tracker **Sprint**. **Original Sprint** does not add a ticket. The list offers the 50 newest sprints by ticket number. The default is the newest of those that is open.

| Metric | Calculation |
|---|---|
| **Committed Tickets** | Related tickets in scope |
| **Completed** / **Completion Rate** | Currently Done / Closed or Archived; ÷ committed |
| **Carry-over** | Due date before the sprint start |
| **Avg Completed Cycle** | Average cycle time of completed tickets |
| **Throughput** | Completed ÷ sprint weeks |
| **Blocked Tickets** / **Blocked Duration** | Currently stopped; total days stopped within the sprint |
| **Not Started** | New or To-Do |

**Sprint Health:** **Risk** if stopped or overdue work; **Watch** if carry-over, not started or returned; otherwise **Good**.

**High-Priority Delivery View:** **Completed On Time** means closed by the due date. **Delayed High-Priority** is every other priority ticket.

> Status is **current**, so a past sprint changes when tickets move.

> **⚠ Review:** **Delayed High-Priority** also includes unfinished tickets that are not yet due, and completed tickets with no due date.

### Ticket Journey Report

| Value | Meaning |
|---|---|
| **Issues** | Tickets in the list |
| **Avg Cycle Time** / **Max Cycle Time** | From each ticket's total journey duration; tickets with zero are left out of the average |
| **Total Returns** | Sum of return counters |
| Stage columns | Elapsed time in each stage; "aug" columns are rework |
| Bottleneck flag | Longest step is 50% or more of **Cycle Total** |

**Tickets Time Report** shows **Dev. Estimate**, **PM Estimate**, **Time Spent** (lifetime, direct, only entries you may view) and **Spent / PM Estimate**: amber above 100%, red above 150%. The total ratio is summed hours ÷ summed estimates.

### Cycle Distribution

Completed tickets with a cycle time, grouped by tracker family, owner or tracker into **0-2d, 3-7d, 8-14d, 15-30d, 30d+**, with average, maximum and the 20 slowest.

### Flow Report

Counts tickets by historical status and tracker at the end of each snapshot day. The default period is the last 14 days; periods over 31 days use weekly points. It shows start and end totals, change and rate per week.

**Ticket Owner Role** starts on **Developer** where that role exists. Select **All roles** to include other owners and tickets with no owner.

**Return Reason Analysis** counts entries into Returned during the period.

> **⚠ Review:** Each entry uses the ticket's **current** Return Reason, not the reason recorded at that return. Performance Returns and QA use the recorded event.

---

## Team Performance

### Ticket Owner Performance

Set **Report Period Start Date (RSD)** and **Report Period End Date (RED)**; the default is last month.

**Ticket Owner Role** starts on **Developer** where that role exists. Select **All roles** to include other owners and tickets with no owner.

**Commitment**

| Code | Meaning |
|---|---|
| A1 | Beginning debt closed during the period |
| A2 | Beginning debt closed after the period |
| A3 | Beginning debt still open |
| A | A1 + A2 + A3: due before RSD and open just before it |
| B | New commitments: due from RSD through RED |
| C | **Total commitment** = A + B |

**Activity:** D = tickets with time logged in the period; E = other tickets updated; F = D + E.

**Completion**

| Code | Meaning |
|---|---|
| H | Committed tickets moved to **Done / Closed** in the period, closed at RED and still closed |
| H+ | Other tickets completed the same way |
| T | Total done = H + H+ |
| I1 / I2 | Due by RED and open at RED: since closed / still open |
| I | Total debt at end = I1 + I2 |

**Other values**

| Value | Calculation |
|---|---|
| **Completion Rate** | H ÷ C |
| **Total Returns During Period** | Return events dated in the period |
| Return rate (owner row) | Tickets returned in the period ÷ T |
| **Average Time for Each Status** | Time within the period, over done tickets that entered the status |
| **Without Update Tickets** | Committed tickets not created or journalled in the period |
| **Tickets Having Idle Time** | Committed tickets Pending or On-Hold during the period |
| **Estimated Rework Logged Time** | Time entries whose date overlaps a rework interval; an estimate |
| Points | Current Complexity Weight, once per ticket |

Select any count to see its tickets. **Return Event Audit** and **Estimated Rework Logged-Time Audit** list every record. **Include locked users** adds inactive owners.

> **Example.** Owner A has 3 debt tickets and 7 new ones (C = 10). Six committed and two other tickets are done. **Completion Rate** is 60%, not 80%.

> **⚠ Review:** The owner return rate counts returns on any ticket but divides by done tickets only, so it can exceed 100%.

### Current Workload Distribution

Open tickets by Ticket Owner: **Total Open**, container work, **Stopped**, **Overdue**, **Priority Open**, without due date, and average and oldest owner age. **Ticket Owner Role** starts on **Developer** where that role exists. Select **All roles** to include other owners and tickets with no owner.

### Status Snapshot

Shows the status each ticket had at a chosen time. Only the **status** is historical. Ticket Owner, project, tracker and priority are today's values.

Tickets must pass **today's** filters before their status is worked out, so an open-only filter hides tickets that were closed after the snapshot time.

1. Open **Team Performance** → **Status Snapshot**.
2. Set **Status** to **any**, and remove filters carried over from another view.
3. Set **Snapshot Time**.
4. Select **Apply**.
5. Check that a ticket you know was closed after that time is listed.

> **⚠ Review:** The view is expected to open with an open-only filter. This has not been checked on the server.

---

## Rework Analysis

### QA & Returns

This PMO view is **not** the Performance **QA / Testers** report.

| Metric | Calculation |
|---|---|
| **Done Tickets** | Done / Closed or Archived in the filtered list |
| **Tickets With Returns** | Any ticket with a return |
| **Return Rate** | Done tickets with returns ÷ done tickets |
| **First Time Pass %** | Done tickets without returns ÷ done tickets |
| **Total Return** | Return events |
| **Rework Time** | Elapsed time in rework stages |
| **Rework Ratio** | Rework time ÷ total journey time |

Rework is split into Development, QA / Feedback, Review and Merge / Final Check. Tables break results down by reason, owner and ticket. The reason table counts **tickets**, not return events, under each ticket's **current** Return Reason.

### Consecutive Returns

Lists tickets whose **total** lifetime returns meet **Minimum returns (inclusive)** (default 3). Expand a ticket under **Individual Return Events**.

> **⚠ Review:** Despite its name, this view counts all returns. In Performance, "consecutive" means repeated returns from the same stage.

---

## Bug Analysis

### Bug Control

Default period: the last 14 days. Rows are grouped by **Bug Source**.

| Value | Calculation |
|---|---|
| **Beginning Bugs** | Open at the start of the period |
| **Found** | Created in the period |
| **Closed** | Moved to a closed status in the period |
| **Ending Bugs** | Open at the end |
| **Start-End Bug Change %** | (Ending − Beginning) ÷ Beginning |
| **Escaped Bugs** | Found bugs with a leakage source |
| **Bug Leakage (%)** | Escaped ÷ Found |
| **Critical Bugs Open** | Important bugs open at the end |
| **Avg Ending Impact** | Average rating of rated ending bugs |
| **Avg Closed Cycle Time** | First In Progress (or creation) to closure, without pauses |

**Critical Bugs Open Detail** risk: **High** if owner age over 14 days or impact 4+; **Medium** if age over 7 or impact 3. Related page risk: **High** if 5+ bugs or average impact 3+; **Medium** if 2+ bugs or average impact 2+.

The page/module charts need a related-page custom field.

> **Example.** 10 bugs at the start, 6 found, 9 closed. Ending is 7 (with no reopenings); change is (7 − 10) ÷ 10 = −30%.

---

## Planning Quality

### Planning & Estimation

Uses the selected sprint's related tickets.

| Metric | Calculation |
|---|---|
| **Planned Tickets** | Sprint tickets |
| **PM Estimated Time** / **Owner Estimated Time** | Sum of Estimated time / Ticket Owner Estimation |
| **Spent Time** | Hours dated between sprint start and due date |
| **Spent vs PM** / **Spent vs Owner** | Spent − estimate |
| **Owner vs PM** | Owner estimate − PM estimate |
| **PM Accuracy** / **Owner Accuracy** | 1 − \|spent − estimate\| ÷ estimate, not below 0 |
| **Commitment Reliability** | Completed ÷ committed |
| **Technical Debt** | Unfinished carry-over tickets |
| **Total / Missing Complexity** | Sum of weights / tickets with empty or zero weight |

Also: field health, **Complexity & Effort by Owner**, **Feature / Improvement Impact Visibility** (one ticket can appear in several impact rows) and **Not Started Tickets**.

> **Example.** PM estimate 100 h, spent 120 h: **Spent vs PM** = +20 h and **PM Accuracy** = 80%.

---

## Time Utilization & Scope Control

The period (default: month to date) selects **time entries**; Redmine filters select tickets.

| Metric | Calculation |
|---|---|
| **Total Spent Time** | Hours in the period |
| **Issues With Time** | Tickets with hours in the period |
| **Sprint Ticket Time** | Hours on non-container tickets with **Original Sprint** |
| **Out-of-Sprint Time** | Hours on non-container tickets without it, **plus** all hours on container tickets |
| **Avg Spent / Issue** | Total ÷ tickets with time |
| **Spent vs Estimate** | Period hours ÷ estimates of tickets with time |
| **Spent vs Calendar** | Period hours ÷ lifetime elapsed time of those tickets |

The **Spent Time: General vs Sprint Tickets** table shows container hours on their own row. Tables break time down by activity, owner and ticket. Hours are credited to the ticket's **Ticket Owner**, not the person who logged them.

> **⚠ Review:** **Spent vs Estimate** and **Spent vs Calendar** compare period hours with whole-ticket values, so a short period looks low.

> **⚠ Review (access):** Some PMO reports may include hours you cannot see elsewhere in Redmine. Apart from the Tickets Time Report, they do not apply Redmine's time-entry visibility. This covers the Executive, Planning, Time Utilization and Ticket Owner Performance views, including its rework audit, and the time logging check in Data Quality. The tickets themselves are still limited to those you can see. The intended access rule is being confirmed.

---

## Data Quality

### Ticket Quality & Data Discipline

**Required fields:** Ticket Owner, Start Date, Due Date, PM estimation (above zero), Priority and, for technical tickets, Original Sprint.

| Value | Meaning |
|---|---|
| Missing field percentages | Tickets missing the field ÷ filtered tickets |
| **Tickets Without Updates** | Not updated for at least **No Update Threshold** days |
| Time logging completeness | Tickets with any time entry ÷ filtered tickets |
| Issue risk | **Risk**: 3+ missing fields, or stale with any missing; **Watch**: any missing or stale; else **Good** |
| Project reliability | Worse of missing % and stale %: **Good** ≤ 5%, **Watch** ≤ 15%, else **Risk** |

Detail lists show at most 150 rows.

### Ticket Original Sprint

Technical tickets only: **Technical Tickets**, **With Original Sprint**, **Missing Original Sprint**, **Completion** and counts per sprint. See the default-filter warning above.
