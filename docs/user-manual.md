# PMO Dashboard: User Manual (draft)

For developers, project managers, QA reviewers and Redmine administrators.

> **Draft status: read before relying on this manual**
>
> - No screenshots of the deployed dashboards were available. This draft is based on the plugin source (version 1.0.0, commit `0019d9b`) and the project documentation.
> - **The deployed version has not been verified.** Labels come from the source code and may differ from your server.
> - Items marked **⚠ Review** are places where sources disagree or behavior is unconfirmed. They are listed in the [reviewer checklist](user-manual-review-checklist.md).
> - All people, tickets and numbers in examples are fictional.

## Contents

1. [Getting started](#1-getting-started)
2. [Running reports](#2-running-reports)
3. [Understanding results](#3-understanding-results)
4. [Troubleshooting](#4-troubleshooting)
5. [Administration](#5-administration)
6. [Other dashboard features](#6-other-dashboard-features)
- [Appendix A: Calculation details](#appendix-a-calculation-details)
- [Appendix B: Glossary](#appendix-b-glossary)
- [Appendix C: Screenshot checklist](#appendix-c-screenshot-checklist)

---

## 1. Getting started

### 1.1 What is in the plugin

The plugin adds one project module, **Dashboard**, with two entries in the project menu.

| Project menu item | What it contains |
|---|---|
| **PMO Dashboard** | Operational and management reports (see [section 6.1](#61-pmo-reports)) |
| **Performance** | Delivery, returns, time and QA results by Ticket Owner or tester |

**Performance** has these report modes (top row of tabs):

| Mode | Purpose |
|---|---|
| **Live Dashboard** | The position on one date |
| **Periodic Report** | Results between two dates |
| **Ad-Hoc Report** | Either of the above, narrowed with Redmine issue filters |
| **Developer of the Month** | A confidential monthly comparison (see [section 6.2](#62-developer-of-the-month)) |

The first three modes each have four sections (second row of tabs): **Tickets**, **Returns**, **Time** and **QA / Testers**.

You see only the tabs your role allows.

### 1.2 Open the Performance dashboard

1. Sign in to Redmine and open your project.
2. In the project menu, select **Performance**.
3. Select **Live Dashboard**, **Periodic Report** or **Ad-Hoc Report**.
4. Select **Tickets**, **Returns**, **Time** or **QA / Testers**.

If **Performance** is missing from the menu, see [4.4 Access denied](#44-access-denied-and-missing-menu-items).

### 1.3 Open a PMO report

1. Open your project.
2. In the project menu, select **PMO Dashboard**. It opens the PMO Control view.
3. Under **Main Dashboards**, select an area, for example **Data Quality**.
4. In the second row of tabs, select a view.

### 1.4 Who can access what

Access is set by role permissions, not by job title. A Redmine administrator grants them.

| To see | Your role needs |
|---|---|
| All PMO reports | **PMO Dashboard** |
| A Performance section | At least one of **Performance Tickets / Returns / Time / QA / Testers — Detail Level 1, 2 or 3** |
| **Ad-Hoc Report** | **View Ad-Hoc Report**, plus the section permission |
| **Developer of the Month** | **View Developer of the Month (confidential)**, plus source access on Tickets, Returns and Time |

Detail levels control which parts of a section you see. **They are independent, not cumulative.** A role with only Level 3 does not see Level 1 content. See [5.3](#53-detail-levels).

As a typical starting point (your administrator decides the actual grants):

| Reader | Common needs |
|---|---|
| Developer | Tickets, Returns and Time at the levels your team agrees |
| Project manager | All sections; **View Ad-Hoc Report** |
| QA reviewer | QA / Testers; **Manage QA scoring corrections** if they review false passes |
| Redmine administrator | Administrators bypass project permission checks |

---

## 2. Running reports

### 2.1 Which mode should I use?

| Question | Use |
|---|---|
| "What is open or overdue right now?" (or on one past date) | **Live Dashboard** |
| "What did we plan and deliver in September?" | **Periodic Report** |
| "Show me the same, but only for Bugs in version 2.1" | **Ad-Hoc Report** |

Past dates reconstruct **status** and recorded history. Fields such as due date, Ticket Owner, Complexity Weight and priority are read as they are **today**. A report for an old period can therefore change when someone edits a ticket.

### 2.2 Choosing Ticket Owners

- Results are attributed to the **current Ticket Owner**, not the assignee, even for past periods.
- The picker is searchable and supports **Select all filtered** and **Clear selection**.
- If you are a project member, you are selected by default.
- Inactive users are not offered in the list. A saved link that includes them still works.
- Selecting several owners gives combined team results, plus owner comparisons if your level allows.

### 2.3 Run a Live report

1. Open **Performance** → **Live Dashboard**.
2. Select a section, for example **Tickets**.
3. Set **As of Date** (today or earlier).
4. Choose **Ticket Owner(s)**.
5. Select **Apply**. Nothing is calculated until you do.

### 2.4 Run a Periodic report

1. Open **Performance** → **Periodic Report**.
2. Select a section.
3. Set **Report Start Date (RSD)**. The default is the first day of the end date's month.
4. Set **Report End Date (RED)**. The default is today. RSD must be on or before RED.
5. Choose **Ticket Owner(s)**.
6. Select **Apply**.

Both dates are included in the period.

### 2.5 Run an Ad-Hoc report

1. Open **Performance** → **Ad-Hoc Report**.
2. Select a section.
3. Set **To**. Set **From** for a period, or leave it blank for a snapshot: "Leave blank for a Live Snapshot as of the To date." **From** is pre-filled with the first of the month, so clear it if you want a snapshot.
4. Choose Ticket Owners.
5. Under **Filters**, add Redmine issue filters. **Status** defaults to any.
6. Select **Apply**. Use **Clear filters** to start again.

Filters test each ticket's **current** values, even when the dates are in the past. In Ad-Hoc Tickets, **Matching Tickets (N)** links to the filtered list, which includes all visible trackers and statuses.

### 2.6 QA / Testers reports

1. Open the mode you want, then **QA / Testers**.
2. Set the date or dates. In Periodic mode the labels are **Report Start Date** and **Report End Date**.
3. Choose **Tester(s)**. Leave it empty for **All testers** (the full QA team).
4. Select **Apply**.

The tester list contains active users who have a role named **QA** or **QA-L2**.

### 2.7 Share a report

There is no share button. The report's settings are in its web address.

1. Set up the report and select **Apply**.
2. Copy the address from your browser.
3. Send it to your colleague.

Tell the recipient:

- They need their own access. They see only data their permissions allow, so their totals can differ from yours.
- The link **recalculates** when opened. It is not a stored snapshot. To keep a fixed record, save or print the page.

### 2.8 Open the underlying tickets

1. Select a linked number. It opens in a new tab.
2. The list shows up to 100 tickets per page.
3. To choose columns and grouping, open **Options → Columns and grouping** and apply.
4. Use **Open matching tickets in Issues (current values)** to continue in Redmine's Issues list.

The Issues list shows **today's** values, so it can differ from a historical report. Very large lists may be too long for a web address.

---

## 3. Understanding results

### 3.1 Rules that apply to every Performance report

**A ticket can count only if:**

- you have permission to see it;
- it is in the selected project, or in a subproject that has the Dashboard module enabled and is not closed (see [4.2](#42-check-project-scope-and-the-dashboard-module));
- it has a **Ticket Owner** you selected, and you can see that field;
- its tracker is **Bug**, **Change Request / Improvement**, **Feature** or **Task (Business Jobs)**. (Ad-Hoc ticket lists and QA have their own tracker rules.)

**N/A** or **Unavailable** means the value cannot be calculated: there is no data to divide by, a target is missing, or you lack permission. It does **not** mean zero.

> **⚠ Review:** If your role shows only some time entries, hours may appear as a low number instead of N/A. This still needs a check with a restricted account.

A subproject contributes only if you hold the same tab levels there that you hold on the report's project. In Ad-Hoc, it also needs **View Ad-Hoc Report** there.

Formulas are in [Appendix A](#appendix-a-calculation-details).

### 3.2 Tickets — Live

**Section 1, Open Tickets.** Open tickets on the As of Date.

| Metric | What counts |
|---|---|
| **Total Open Tickets** | Open tickets. **New** and **On-Hold** are excluded. |
| Stopped / Ongoing | Subsets of the total. Stopped means **Pending**. |
| **Not Overdue Open Tickets** | Not yet overdue on the As of Date (see below), or with no due date |
| Due soon | Not overdue, and due no later than two days after the As of Date |
| **Overdue - Already Started** | Overdue, with evidence of **In Progress** by the date |
| **Overdue - Not Touched** | Overdue, no such evidence |
| **Sum of Complexity Weight** | Current weights of the tickets in the group |

**When a ticket becomes overdue** depends on the date you choose:

| As of Date | A ticket due on that date and still open is |
|---|---|
| Today | Not overdue. It has until the end of the day. |
| A past date | **Overdue**, shown as 0 days overdue |
| Any date in **Ad-Hoc** | Not overdue |

For a past date, Live and Ad-Hoc can therefore show different overdue totals.

**Section 2, Delivery Metrics (All Tickets Due by Date).**

| Metric | What it measures |
|---|---|
| **Done Tickets / Due Tickets** | Share of tickets due by the date that are done |
| **Done Weight / Due Weight** | The same, weighted by Complexity Weight |
| **Average Monthly Delivered** | Average over the last three completed months |

Excluded: tickets with no due date, and **Archived** or **Ongoing** tickets. The default target is 90%.

Find the tickets with **View contributing tickets** or any linked count.

> **Example.** On 15 October, Sam Rivera owns six tickets due by that date. Four are done. **Done Tickets / Due Tickets** is 4 / 6 = 66.7%. A seventh ticket with no due date is not counted.

### 3.3 Tickets — Periodic

The period report compares the work **expected** with the work **delivered**. Current **Archived**, **Ongoing** and **On-Hold** tickets are excluded.

**Expected work** has three parts. A ticket is counted in only one, in this order:

1. **Debt at RSD:** open the day before the period, and already past due.
2. **Assigned Hotfixes:** priority named exactly **Immediate/Hot Fix**, moved to **To-Do** under its current owner during the period, due by RED.
3. **Planned Assigned Tasks:** due date inside the period.

A ticket closed before RSD is not expected.

| Metric | Meaning |
|---|---|
| **Expected Total** | Debt + planned + hotfixes |
| **Completed from Expectation** | Expected tickets delivered |
| **Debt at RED** | Expected tickets not delivered |
| **Other Done Tickets (Not Expected)** | Delivered in the period but not expected |
| **Total Done** | Completed from Expectation + Other Done |
| **Still Open Now** | Debt still open today |

The **Overdue at Report End Date** link above the results lists overdue tickets. A ticket still open on a past end date that is also its due date counts as overdue there.

A ticket is **delivered** only if it has a recorded Done or Closed date inside the period, was Done at RED, **and is still Done now**. Reopening it removes it from past results.

Check **Data Quality and Scope** for tickets excluded or flagged: no weight, no due date, no recorded completion date, excluded status, and others.

> **Example.** For September, Priya Shah has 2 debt tickets, 5 planned and 1 hotfix: **Expected Total** 8. She delivers 6 of them plus 2 unplanned. **Debt at RED** is 2 and **Total Done** is 8. Completion of expected work is 6 / 8 = 75%, not 100%.

### 3.4 Returns

A **return** is one change of status into **Returned** from **Feedback**, **Review**, **Ready to Merge**, **Final Check** or **Done / Closed**. For **Task (Business Jobs)**, only Feedback, Final Check and Done / Closed count.

A **consecutive return** is a return from the same stage as the previous return. Counts add up over the ticket's life and never reset.

**Live Returns** looks at **open** tickets (New, On-Hold and closed are excluded; Ongoing is included). History stops at the selected date.

**Periodic Returns** looks at **Completed from Expectation** tickets, with their full history through RED, including returns before RSD.

| Metric | What it measures | Notes |
|---|---|---|
| 0 / 1 / 2 / 3 / 3+ return | Tickets by number of returns | Here **3+** means four or more |
| Consecutive 1 / 2 / 2+ | Tickets by consecutive returns | **2+** means three or more |
| **Total Return Incidents** | All returns, not tickets | |
| **Incidents per Returned Open Ticket** | Average returns among tickets returned at least once | A number, not a percentage. Lower is better. |
| **Non-Merge Incidents per Returned Open Ticket** | Same, without merge-conflict returns | Unavailable if any reason is unknown |
| Return Types (R1–R5) | Stage the ticket was returned from, and top reason | Its **Return Rate** is a percentage: returned open tickets ÷ all open tickets |

Find tickets by selecting any count, or see **Returned Tickets with Unavailable Incident Reasons**. To see one ticket's events, use **Return History** (**PMO Dashboard** → **Issue Detail**).

The **Return Count** field on a ticket is its lifetime total. It can be higher than a historical report.

> **Example.** Ticket #1201 goes Feedback → Returned, then Feedback → Returned, then Final Check → Returned. It has 3 incidents and 1 consecutive return. Ticket #1202 was returned once. **Incidents per Returned Open Ticket** = 4 / 2 = 2. Tickets with no returns are not in the divisor.

### 3.5 Time — Live

| Area | What it shows |
|---|---|
| Developer comparison | Open tickets, PM Estimate, logged time on open tickets, qualifying tickets, effort variance |
| Ticket age | Days since the owner's **To Do**, in groups 0–15, 16–30, 31–60 and over 60. Ongoing is excluded. |
| **Total PM Estimate for Active Tickets** | Estimates on open tickets, excluding Ongoing |
| **Visible Spent Time on Active Tickets** | Logged time you are allowed to see |
| **Time Difference** | Spent minus estimate. **Positive means over the estimate.** |
| **Ticket Effort Variance %** | Planned effort to date compared with actual. **Positive means less time than planned.** Overdue tickets are left out, and so are tickets without a usable start date, due date, estimate or visible time. |
| **Ticket Owner Time** | The owner's own logged hours against their share of the estimate (default 90%) |
| Work / Rework | Logged time split between first-time work and rework |
| Productivity | Delivered Complexity Weight per logged hour |

**Note that Time Difference and Effort Variance use opposite signs.**

> **Example.** Planned effort to date is 20 h and actual time is 24 h. **Ticket Effort Variance %** = (20 − 24) / 20 = −20%, which is beyond the −10% red cutoff.

> **⚠ Review:** Older documentation describes an **Estimate Balance** layout for Live Time. In the source, that layout appears only in Ad-Hoc. Check your deployed page.

### 3.6 Time — Periodic

| Metric | What it measures | Records counted |
|---|---|---|
| **Last Owner DTC** (days) | Days for the current owner to close the ticket, from their first To Do | Completed tickets with a usable start date and matching closing owner |
| **Ticket Total DTC** (days) | Days from the first To Do by any owner to closure | Completed tickets with a usable start date |
| **Priority Ticket Total DTC** (days) | The same, for **Urgent** and **Immediate** | |
| **Ticket Cost (Est. vs Actual)** (h) | PM estimates against all contributors' lifetime hours through RED | Completed tickets with a positive estimate |
| **Owner Hours on Completed Expected Tickets** (h) | Owner's hours in the period against their share of the estimate | |
| **Owner Logged Time — Other Tickets** (h) | Hours on work outside the owner's expectation | |
| **Owner Hours Logged in the Report Period** (h) | All the owner's hours against working-day capacity | Includes archived, ongoing and On-Hold time |
| **Average Logged Time per Owner-Workday** (h/day) | Hours divided by working days | |
| **Delivered Expected Complexity Weight / Owner Hour** (CW/h) | Delivered weight per hour spent on the expected portfolio | |

**Personal** hours follow the person the time entry is logged **for**, on its **spent on** date. **Ticket cost** counts everyone's hours on the ticket. Do not compare them as if they were the same total.

**Coverage and Settings** lists what was left out and why. Linked values open the tickets or time entries.

> **Example.** Lee Chen logs 150 h in a month with 20 workdays at 8 h. Capacity is 160 h. Total deviation (Actual − Plan) is −10 h, or 6.25%, shown green. The average is 7.5 h per workday.

### 3.7 QA / Testers

Live shows open work and queues on the date. Periodic shows tickets **closed during the period** that were still completed at its end. Unlike Periodic Tickets, a later reopening does not remove them. The Periodic test queue is separate: it shows tickets still waiting in Feedback or Final Check at the end date.

Technical trackers are **Bug**, **Change Request / Improvement** and **Feature**. **Task (Business Jobs)** appears only in **Task Feedback**.

| Area | Meaning |
|---|---|
| Open/Closed tickets and Bugs | Counts of technical work |
| Bugs found by QA | Bugs with **Detected By** = QA, credited to the person who **created** the bug |
| Test Escape Bugs | Bugs whose **Bug Source** is **Test Escape** |
| **Test Workflow** | Two gates: **QA** (Feedback) and **QA-L2** (Final Check): **Tested**, **Passed**, **Returned**, test queue, **Close to due date** (next three days) |
| **False Passes charged to QA** | Passed by QA, later returned with reason **False QA Pass** |
| **Test Score** | Credits for bugs found, penalties for false passes and escapes |
| **Time** | Days in gate, logged work and rework hours, processed CW/h |
| **Task Feedback** | Testing time on business tasks by assignee |

Only time logged with the activity **Test / QA / Feedback** counts as QA testing time. Test results (**Tested**, **Passed**, **Returned**) are credited to the user who changed the status.

**Where to find tickets:** select a linked value, or open **Live QA queue (N)**, **Tested tickets and Complexity Weight**, **Bug detection and Test Escapes**, **False Test Pass review** or **QA testing time details**.

**What can exclude a record:** Rejected or Duplicate bugs; a missing or hidden return reason (shown as pending, not penalized); a missing or ambiguous **Detected By** field.

**Test escapes** need exactly one **relates** link to a qualifying technical ticket before anyone is penalized. Without it, the escape is still counted for **All testers** but has no score, and it does not count for any selected tester.

> **Example.** In a month, Noor Ali finds a QA bug with weight 3 (+3), has one false pass on a ticket with weight 2 (−2), and one test escape with a bug weight of 1 (−2). **Total Score** = 3 − 2 − 2 = −1.

---

## 4. Troubleshooting

### 4.1 A ticket is missing

Check in this order:

1. [ ] Can you open the ticket directly in Redmine?
2. [ ] Is its project in scope? ([4.2](#42-check-project-scope-and-the-dashboard-module))
3. [ ] Is its **Ticket Owner** filled in, visible to you, and selected? The assignee does not count.
4. [ ] Is its tracker one the report uses?
5. [ ] Is its status excluded? (Live Tickets: New, On-Hold. Periodic Tickets: current Archived, Ongoing, On-Hold.)
6. [ ] Does it have the due date the metric needs? (See [4.3](#43-a-total-is-unexpected).)
7. [ ] In Ad-Hoc, do its **current** values pass every filter?
8. [ ] In QA, is the right tester selected?

### 4.2 Check project scope and the Dashboard module

1. Note which project's **Performance** page you are on. Scope is that project and its subprojects at any depth.
2. For the ticket's project, open **Settings** and confirm the **Dashboard** module is selected.
3. Confirm the project is not closed. A closed project removes its **whole branch**.
4. A subproject with the module off is removed **on its own**; its enabled subprojects still count.
5. Confirm your role in that subproject has the same section levels as on the report project, and **View Ad-Hoc Report** for Ad-Hoc.

Steps 1–4 apply to the Performance **and** PMO reports. Step 5 applies to Performance.

### 4.3 A total is unexpected

**Check dates**

- [ ] Are **As of Date**, **RSD**/**RED** or **From**/**To** what you intended?
- [ ] Has the due date changed since? Reports use the current due date.
- [ ] For Periodic delivery, was the ticket reopened after RED?

**Check ticket history** (open the ticket and read its **History**, or use **Issue Detail**)

- [ ] Is there a recorded change to Done / Closed inside the period?
- [ ] Is there a **To Do** entry? DTC, age and hotfix rules depend on it.
- [ ] Are returns recorded as changes **into Returned**? Returned → In Progress is not another return.
- [ ] Was the Ticket Owner changed? The current owner receives the past results. Select **View Ticket Owner changes** on the report.

**Check what you are comparing**

- [ ] Same mode, project, owners and viewer?
- [ ] Tickets or incidents? Return incidents can exceed ticket counts.
- [ ] Personal hours or ticket cost? (See [3.6](#36-time--periodic).)
- [ ] **3+ returns** means four or more.
- [ ] Live Tickets counts Ongoing as open, but delivery metrics exclude it.

### 4.4 Access denied and missing menu items

| Symptom | Likely cause |
|---|---|
| No **Performance** or **PMO Dashboard** menu item | **Dashboard** module off, or no related permission |
| 403 on the Performance page | Your role has no section permission |
| 403 on a drill-down link | The list needs a detail level you do not have |
| A number is not a link | Same: you can see the total but not its tickets |
| No **Ad-Hoc Report** tab, or 403 on a shared Ad-Hoc link | **View Ad-Hoc Report** missing on the report's project |
| Ad-Hoc totals are lower than expected, with no error | **View Ad-Hoc Report** missing on a subproject. Its tickets are left out. |
| 404 | Unknown section or metric in the address, a selected owner who is not in the report's scope, or an invalid or future date in **QA / Testers** |

To resolve it, send your administrator the full address, the project, your role, and the time. Do not send passwords.

### 4.5 A value is N/A or Unavailable

- [ ] Is the divisor zero (no due, returned or completed tickets)?
- [ ] Do you have **View spent time** on every project in the report? Missing it gives N/A. If you can see only some entries, the total may be too low instead (see [3.1](#31-rules-that-apply-to-every-performance-report)).
- [ ] Is a Return Reason missing or hidden?
- [ ] Is Complexity Weight or PM Estimate empty?
- [ ] Is a target or user target field missing? Private user fields are hidden from non-administrators.
- [ ] Is there no activity named **Development** (development ratios) or **Test / QA / Feedback** (QA time)?

### 4.6 Error messages

| Message | What to do |
|---|---|
| "Choose a valid As of Date on or before today." | Pick today or earlier |
| "Choose valid report dates: RSD must be on or before RED, and RED must be on or before today." | Fix the order or the future date |
| "Choose a valid To date on or before today. From can be blank or on or before To." | Fix **To** or **From** |
| "Review the Ad-Hoc filters and apply again." | A filter is incomplete or invalid |
| "Select a Return Reason for this return before saving." | Choose a reason when moving a ticket to Returned |

In **QA / Testers**, an invalid or future date shows a 404 page instead of a date message.

---

## 5. Administration

### 5.1 Enable the module

1. Open the project → **Settings**.
2. In the project modules list, select **Dashboard**.
3. Save. Repeat for each subproject that should contribute.

### 5.2 Grant permissions

1. Open **Administration** → **Roles and permissions**.
2. Select a role.
3. Under **Dashboard**, select the permissions.
4. Save.

| Permission | Allows |
|---|---|
| **PMO Dashboard** | All PMO reports |
| **Performance Tickets / Returns / Time / QA / Testers — Detail Level 1, 2, 3** | Performance content at that level |
| **View Ad-Hoc Report** | Ad-Hoc mode |
| **Manage QA scoring corrections** | Exclude or reinstate false passes |
| **Assign historical return reasons** | Add a reason to an old return that has none |
| **View Developer of the Month (confidential)** | View the award report |
| **Manage Developer of the Month review decisions (confidential)** | Record review decisions |

The last five apply to project members only.

### 5.3 Detail levels

Each report block and ticket list requires **exactly one** level.

- When you select a higher level on the role form, the lower ones are selected for you. You can clear them.
- To change which level a block needs: **Administration** → **Plugins** → **PMO Dashboard** → **Configure** → **Performance Dashboard - Detail Levels**.

Defaults in summary:

| Section | Level 1 | Level 2 | Level 3 |
|---|---|---|---|
| Tickets | Summaries, trends, Plan / Actual | Comparisons, breakdowns, data quality | — |
| Returns | Summaries, distributions, trends | Comparisons, coverage | Reason breakdown and event history |
| Time | Age, effort, productivity, overview | Comparisons, planned effort, activity, Work/Rework | Owner time, ticket cost, user logs, coverage, rework audit |
| QA / Testers | Totals, queue totals, time summary | Comparisons, workflow, queue assignees, Task Feedback | False pass audit, escape audit, correction history |

Ticket lists need Level 2 by default. Sensitive lists (such as unknown return reasons, ticket cost, logged hours, false passes and owner changes) need Level 3.

After upgrading from an earlier version, review each role. Migrations preserve previous access by granting levels explicitly.

### 5.4 Ad-Hoc access

The upgrade grants **View Ad-Hoc Report** to a role named **Project Manager** only. Grant it to other roles as needed, on the report project and each contributing subproject. A subproject without it is left out of the totals, with no error. The user still needs the section's detail levels.

### 5.5 QA scoring corrections

**Requirements:** **Manage QA scoring corrections** on both the report project and the ticket's project, and the access level for the false pass review.

1. Open **QA / Testers** and run the report.
2. Open **False Test Pass review**.
3. On the ticket's row, open the review action.
4. Select **Exclude from QA scoring** or **Reinstate in QA scoring**.
5. Enter a **Reason for correction**.
6. Select **Save correction**.

Corrections are added to an audit history. They do not edit the ticket's journal.

### 5.6 Historical return reasons

This is a separate permission from QA corrections.

1. Open the ticket in **Issue Detail** and find **Return History** (also available from the QA review).
2. On a return with no recorded reason, select **Assign Return Reason**.
3. Choose a **Return Reason** and fill in **Confirmation / explanation**.
4. Select **Save assigned reason**.

The original journal and the **Return Count** do not change. A reason recorded at the time of the return cannot be overwritten.

> **⚠ Review:** The project records do not confirm this feature on the deployed server. The required-reason rule for new returns ([5.7](#57-return-reason-on-new-returns)) is recorded as confirmed on 30 December, but its API, bulk update and workflow-permission behavior still needs a server check.

### 5.7 Return Reason on new returns

Moving a ticket to **Returned** requires a Return Reason when the field is enabled for that ticket. This applies whether or not the project uses the Dashboard. API and bulk updates must send the reason with the status.

Also set **Return Reason** to required for **Returned** under **Administration** → **Workflow** → **Field permissions**, and make sure users can see and edit it.

### 5.8 Plugin settings

**Administration** → **Plugins** → **PMO Dashboard** → **Configure**.

| Group | Settings |
|---|---|
| **Performance Dashboard** | **Delivery Target (%)** (90); **Live Ticket Owner PM Estimate Share (%)** (90); user fields for **Expected Monthly Ticket Count** and **Expected Monthly Complexity Weight** |
| **Developer of the Month** | Criterion weights (must total 100), targets, limits, optional minimums |
| **Performance Dashboard - Detail Levels** | Level required per report and ticket list |
| **Periodic Time — Targets** | Last Owner DTC, Ticket Total DTC, Priority Ticket Total DTC targets (calendar days; a blank Last Owner target uses the Ticket Total target); **Development to Total Ticket Time Estimation Ratio (%)** |
| **Performance Time — Working Calendar and Thresholds** | Working weekdays; default hours per day (8); holidays (`YYYY-MM-DD`); weekly-hours user field; estimate overrun allowance (10%); SV warning threshold (10%) |

Default DTC targets are 7 days (general) and 3 days (priority). Changing settings changes how **past** reports are calculated.

### 5.9 Fields, roles and names the reports rely on

The plugin uses fixed custom field IDs. Verify them on your server, and do not create duplicates.

| Field | ID |
|---|---|
| Ticket Owner | 57 |
| Ticket Owner Estimation | 56 |
| Bug Source | 63 |
| Bug Impact Rating | 65 |
| Return Reason | 66 |
| Original Sprint | 68 |
| Complexity Weight | 70 |
| Feature Impact Checklist | 73 |

**Detected By** is matched by name. Tracker names, status names, the roles **QA** and **QA-L2**, and the activities **Development** and **Test / QA / Feedback** are also matched by name. Renaming them changes results.

### 5.10 For developers and server operators

- Requires Redmine 6.0 or later.
- Apply migrations: `RAILS_ENV=production bundle exec rake redmine:plugins:migrate NAME=redmine_ticket_journey`, then restart Redmine and republish assets if needed. Follow [deployment.md](deployment.md).
- Run tests **only** on a test instance: `bundle exec rake redmine:plugins:test NAME=redmine_ticket_journey RAILS_ENV=test`.
- Business rules: [reporting-rules.md](reporting-rules.md). Known issues: [known-issues.md](known-issues.md).

---

## 6. Other dashboard features

### 6.1 PMO reports

All require the single **PMO Dashboard** permission.

| Main Dashboard | Views |
|---|---|
| **Executive Dashboards** | Executive Overview, Team Member Performance, Bug & Quality Risk, Technical Debt |
| **Project Control** | PMO Control, Project Health, Release Readiness, Aging / SLA Risk, Priority / SLA Risk, Issue Detail |
| **Sprint Delivery** | Sprint Delivery, Ticket Journey Report, Cycle Distribution, Flow Report, Priority / SLA Risk, Issue Detail |
| **Team Performance** | Ticket Owner Performance, Current Workload Distribution, Status Snapshot, Ticket Journey Report, Issue Detail |
| **Rework Analysis** | QA & Returns, Consecutive Returns, Flow Report, Issue Detail |
| **Bug Analysis** | Bug Control, Aging / SLA Risk, Priority / SLA Risk, Release Readiness, Issue Detail |
| **Planning Quality** | Planning & Estimation, Ticket Journey Report, Current Workload Distribution, Issue Detail |
| **Time Utilization & Scope Control** | Time Utilization & Scope Control, Current Workload Distribution, Ticket Journey Report, Flow Report, Issue Detail |
| **Data Quality** | Ticket Quality & Data Discipline, Ticket Original Sprint, Issue Detail |

PMO reports use their own rules. **Do not expect their totals to match Performance.** For example, they apply their own default status and tracker filters, and some may include hours you cannot see elsewhere (access rule being confirmed). What each metric counts is in [PMO Report Metrics](user-manual-pmo-reports.md).

#### Run a PMO report

1. Open the view.
2. Check the Redmine filters, then adjust them. Filters can carry over from the view you came from. Saved queries appear under **Saved Report Queries**.
3. Set any view-specific control (below).
4. Select **Apply**.

| View | Controls |
|---|---|
| Executive views | **Executive Period** (**Last Month**, **Last 3 Months**, **Custom Period**), **Period Start**, **Period End**; Team Member Performance also has **Commitment Sprint**, and Technical Debt has **Period Sprint** |
| Sprint Delivery, Planning & Estimation | **Sprint** |
| Ticket Owner Performance | **Report Period Start Date (RSD)**, **Report Period End Date (RED)**, **Ticket Owner**, **Ticket Owner Role**, **Locked Users**, **Apply Report** |
| Flow Report | **Period Start**, **Period End**, **Ticket Owner Role** |
| Current Workload Distribution | **Ticket Owner Role** |
| Status Snapshot | **Snapshot Time** |
| Bug Control, Time Utilization | **Period Start**, **Period End** |
| Aging / SLA Risk | **Group By**, **Age Calculation** |
| Cycle Distribution | **Group By** |
| PMO Control, Data Quality | **No Update Threshold** (default 7 days) |
| Consecutive Returns | **Minimum returns (inclusive)** (default 3) |

**Ticket Owner Role** starts on **Developer** where that role exists. Select **All roles** to include everyone.

#### Export from Ticket Journey Report

1. Open **Ticket Journey Report** and apply your filters.
2. Select **Export**.
3. Choose **Ticket Journey CSV** (durations and return counters) or, where shown, **Tickets Time CSV** (estimates, lifetime logged hours and ratios).

**Issue Detail** shows one ticket's **History Summary**, **History Detail**, **Status Time Detail**, **Assignment Time Detail** and **Return History**.

The plugin also adds **Return Count** as an Issues column you can filter, sort and export.

### 6.2 Developer of the Month

A confidential comparison for one completed month.

1. Open **Performance** → **Developer of the Month**.
2. Choose a **Reporting month** (the previous month by default).
3. Choose the **Developer roster**.
4. Select **Apply**.
5. Read **Executive comparison – Month YYYY** and the individual scorecards.
6. Optional: **Export provisional CSV (recalculates using current data)**.

| Criterion | Weight | Target | Limit |
|---|---|---|---|
| Delivery | 40% | 90% | 60% |
| Quality (first-time pass) | 30% | 90% | 70% |
| Efficiency | 20% | 1.50 CW/h | 1.00 CW/h |
| Ticket Age (average Last Owner DTC) | 10% | 10 days | 20 days |

**Limit** is the eligibility cutoff. A developer below it (for Ticket Age, above it) is **Ineligible**: still ranked, but cannot lead.

Developers are ranked by total score, then Quality. No leader is named while:

- a flag marked **Escalate** is unresolved (a **Review** flag alone does not hold the lead);
- any developer's eligibility is **Pending**;
- the award and its source reports cover different projects; or
- the top two eligible developers tie exactly on score and Quality.

**Review a flag** (needs the manage permission):

1. In the comparison table, select **Review & Resolve** (it can read **Review** or **Escalate**).
2. Choose **Exclude from this criterion**, **Accept flag; retain original Quality**, or **Reopen / reinstate**.
3. Fill in **Decision** and **Reason**.
4. Select **Save decision & recalculate**. See **Decision audit history**.

Results are provisional. They recalculate from current data.

---

## Appendix A: Calculation details

### A.1 Tickets

| Value | Calculation |
|---|---|
| Delivery ratio | Done tickets ÷ tickets with current due date on or before the report date |
| Weight ratio | Done weight ÷ due weight |
| Average monthly delivered | Last three completed months' total ÷ 3, and ÷ number of owners for several owners |
| Expected Total | Debt at RSD + Planned Assigned Tasks + Assigned Hotfixes |
| Expected Total (delivery) | Completed from Expectation + Debt at RED |
| Total Done | Completed from Expectation + Other Done (Not Expected) |

Trends use weeks starting Monday; ranges over 120 days use months.

### A.2 Returns

| Value | Calculation |
|---|---|
| Incidents per returned ticket | All incidents ÷ tickets with at least one return |
| Non-merge incidents per returned ticket | Non-merge incidents ÷ the same returned tickets (including merge-only ones) |
| First-time pass % | Tickets with no returns ÷ population |
| Consecutive returns | Number of returns whose source stage equals the previous return's |

### A.3 Time

| Value | Calculation |
|---|---|
| Ticket Effort Variance % (Live) | (planned effort to date − actual) ÷ planned × 100. Uses only active tickets that are not overdue, with a start date reached, a due date after it, a working day between them, a positive estimate and visible time. |
| Time Difference (Live) | spent − estimate |
| Owner estimate | PM estimate × owner share (default 90%) |
| DTC | Mean calendar days; same-day closure is 0; pauses included |
| DTC, ticket cost deviation | Plan − Actual |
| Owner Hours on Completed Expected Tickets | Plan = share × PM estimate; deviation Plan − Actual |
| Other Work | Plan is 0; Plan − Actual |
| Total and average daily hours | Actual − Plan |
| Capacity | Workdays × each owner's daily hours |
| CW/h actual | Delivered expected weight ÷ owner hours on the whole expected portfolio, including unfinished work |
| CW/h plan | Portfolio weight ÷ (share × portfolio PM estimate) |
| CW/h deviation | Actual − Plan |

Colors: positive is favorable, negative unfavorable. For total and daily hours, under 10% deviation is green, 10–50% amber, and over 50% red, in either direction. Ticket cost overrun within the allowance is amber, beyond it red.

**Last Owner DTC start:** the first recorded To Do in the owner's uninterrupted assignment. If the ticket was already in To Do when reassigned, the reassignment date is used, provided the previous owner is confirmed to have logged no time.

Team results pool the underlying totals. They do not average individual owners' ratios.

### A.4 QA score

| Event | Points |
|---|---|
| Bug found by QA | +1 × Complexity Weight |
| False pass | −1 × Complexity Weight |
| Test escape | −2 × Bug Complexity Weight |

A **false pass** is a Feedback → Review pass followed by a return from Review, Ready to Merge or Final Check with reason **False QA Pass**.

A **test escape** penalizes the person who closed, from Final Check, the one related technical ticket that was completed before the bug was created. If there is no single related ticket, the escape is counted but not scored.

Bug credit goes to the bug's author, not to the person who changed its status.

### A.5 Developer of the Month

| Criterion | Value | Normalized score (maximum 100) |
|---|---|---|
| Delivery | Completed expected weight ÷ expected weight | The percentage itself |
| Quality | First-time passes ÷ completed expected tickets | The percentage itself |
| Efficiency | CW per hour | actual ÷ target × 100 |
| Ticket Age | Average Last Owner DTC | target ÷ actual × 100; 0 days scores 100 |

Points = normalized score × weight ÷ 100. Delivery and Quality are **not** divided by their 90% targets.

QA flags are raised at 3 or more incidents or 2 or more repeats, and escalate at 4 or more incidents or 3 or more repeats.

---

## Appendix B: Glossary

| Term | Meaning |
|---|---|
| **Ad-Hoc Report** | A Live or Periodic report narrowed by Redmine filters |
| **As of Date** | The date a Live report describes |
| **Close to due date** | Due within the next three days (QA) |
| **Complexity Weight (CW)** | A ticket's size value |
| **Consecutive return** | A return from the same stage as the one before |
| **Debt** | Expected work that is past due and not delivered |
| **Detail Level** | One of three independent access levels per section |
| **DTC** | Calendar days from To Do to closure |
| **Expected work** | Debt, planned tickets and hotfixes for a period |
| **False pass** | A QA pass later returned as **False QA Pass** |
| **PM Estimate** | The ticket's estimated hours |
| **Return** | A change of status into Returned from a qualifying stage |
| **RSD / RED** | Report Start Date / Report End Date |
| **SV** | Schedule variance, used by the SV warning setting |
| **Test escape** | A bug that testing should have caught |
| **Ticket Owner** | The custom field that assigns results; not the assignee |

---

## Appendix C: Screenshot checklist

Capture from the deployed server with a test or fictional dataset where possible. Hide real names, hours and Developer of the Month results.

For each capture, record the date, project, role and report address.

| ✔ | # | Screen | Must be visible |
|---|---|---|---|
| ☐ | 1 | Project menu | **PMO Dashboard** and **Performance** |
| ☐ | 2 | Project settings | **Dashboard** module |
| ☐ | 3 | Performance header | All mode and section tabs |
| ☐ | 4 | Live Tickets filters | **As of Date**, **Ticket Owner(s)**, **Apply** |
| ☐ | 5 | Owner picker open | Search, **Select all filtered**, **Clear selection** |
| ☐ | 6 | Live Tickets results | Sections 1 and 2 |
| ☐ | 7 | Periodic Tickets | Plan / Actual Results and Data Quality and Scope |
| ☐ | 8 | Ad-Hoc | **From**, **To**, **Filters** |
| ☐ | 9 | Ticket drill-down | Columns options and Issues link |
| ☐ | 10 | Live Returns | Comparison table and metric cards |
| ☐ | 11 | Periodic Returns | Cards and distributions |
| ☐ | 12 | Live Time | Time Difference and Effort Variance cards |
| ☐ | 13 | Periodic Time | Plan / Actual table and Coverage and Settings |
| ☐ | 14 | QA Live and Periodic | Test Workflow and Test Score |
| ☐ | 15 | False Test Pass review | Review action |
| ☐ | 16 | Return History | Assign Return Reason |
| ☐ | 17 | Access denied | A 403 from a restricted drill-down |
| ☐ | 18 | Role form | All Dashboard permissions |
| ☐ | 19 | Plugin configuration | Every setting group |
| ☐ | 20 | PMO tab rows | **Main Dashboards** and views |
| ☐ | 21 | Ticket Journey Report | **Export** menu |
| ☐ | 22 | Developer of the Month | Comparison and Review & Resolve |
