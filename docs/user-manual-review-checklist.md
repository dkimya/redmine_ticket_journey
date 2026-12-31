# User Manual: Reviewer Checklist

Companion to [user-manual.md](user-manual.md). Based on source at commit `0019d9b`. Nothing here has been run: there was no Ruby or Redmine environment, and no screenshots of the deployed dashboards.

A second source review at the same commit confirmed P1–P13 and most of D1–D16, and added N1–N17. Wording the source settles has been corrected in both manuals. A ticked row should mean checked on a server or decided by the owner, so every row is still open. **"Decision"** marks a policy point and **"Server check"** marks behavior the source cannot prove.

## A. Differences and open points to resolve

| ✔ | # | Item | What disagrees or is unknown | Where to look |
|---|---|---|---|---|
| ☐ | D1 | Deployed version | Not verifiable. No deployed screenshots in the supplied folder; the only image is a feedback mind map for Data Quality. Some deployments on 26 December are recorded, but without a commit. **Server check.** | `docs_from_hadi/`, [known-issues.md](known-issues.md) |
| ☐ | D2 | Live Time layout | Docs describe **Estimate Balance** and a spent-time reconciliation. Source shows that layout only in Ad-Hoc; standard Live shows **Time Difference**. | `app/views/performance_dashboard/time.html.erb`, [reporting-rules.md](reporting-rules.md) |
| ☐ | D3 | Return percentages | Older docs describe percentage cards and 10% / 50% thresholds. Source shows incidents per returned ticket. A real **Return Rate** percentage remains in **Return Types**; the manual now covers it. | [reporting-rules.md](reporting-rules.md), `app/views/performance_dashboard/returns.html.erb`, `_return_types.html.erb` |
| ☐ | D4 | "Planned" statements | Older text calls Periodic sections planned or unimplemented. Source implements them. | [reporting-rules.md](reporting-rules.md) |
| ☐ | D5 | Performance setup doc | Says not deployed and describes one **Performance Dashboard** permission. Its setup step 6 says to select one Ticket Owner; later sections cover several. Source has detail levels and multi-select. | [performance-setup.md](performance-setup.md) |
| ☐ | D6 | Deployment doc permission | Tells the admin to enable **Performance Dashboard**, which no longer exists as a permission. The label remains in the locale file. | [deployment.md](deployment.md), `config/locales/en.yml`, `init.rb` |
| ☐ | D7 | README | Mentions only the PMO permission and still calls the module Ticket Journey. | `README.md` |
| ☐ | D8 | Development activity | Older text allows configured activity IDs. Source and the newer spec use the activity named **Development**. | [periodic-time-spec.md](periodic-time-spec.md), [reporting-rules.md](reporting-rules.md) |
| ☐ | D9 | Ticket Total DTC | Older definition: creation to closure. Current: first To-Do to closure. **Decision:** do the configured targets still fit? | [periodic-time-spec.md](periodic-time-spec.md), [reporting-rules.md](reporting-rules.md) |
| ☐ | D10 | Due soon windows | Tickets: today through +2 days. QA **Close to due date**: today through +3. **Decision:** is the difference intended? The on-screen label reads "<3 days". | `app/models/ticket_journey_performance.rb`, `app/models/ticket_journey_qa_report.rb` |
| ☐ | D11 | Opposite signs | **Time Difference**: positive is over estimate. **Effort Variance %**: positive is under. **Decision:** are opposite signs intended? | `app/views/performance_dashboard/_time_difference.html.erb` |
| ☐ | D12 | Delivered rules differ | Periodic Tickets requires still Done now; QA Periodic does not. | [periodic-tickets-spec.md](periodic-tickets-spec.md), `app/models/ticket_journey_qa_report.rb` |
| ☐ | D13 | Total Done label | **Total Done** in one place, **Total Actual Done** in another. | `app/views/performance_dashboard/periodic_tickets.html.erb` |
| ☐ | D14 | Award Delivery and Quality scoring | Targets are 90%, but the score uses the raw percentage, not percentage ÷ target. **Decision** for the business owner. | `lib/ticket_journey/developer_award.rb` |
| ☐ | D15 | Unverified on server | Periodic pages: deployment and matching headline values were user-confirmed on 26 December; ticket-level checks are not. New-return workflow: recorded as confirmed on 30 December; API, bulk and workflow permissions are not checked. Historical reason assignment is unverified. No server confirmation was found for detail levels or the Ad-Hoc permission. **Server check.** | [known-issues.md](known-issues.md) |
| ☐ | D16 | Feedback mind map | Lists requested Data Quality changes. Some already exist in source, such as **Total Augmented Time**; others were not traced. The manual describes only what the source contains. | `docs_from_hadi/Feedback_Ticket Quality and Data Discipline.png` |

### PMO report findings

Read from code only; none reproduced on a server. Source: `app/controllers/ticket_journey_controller.rb` and the named view.

| ✔ | # | Item | Finding | Where to look |
|---|---|---|---|---|
| ☐ | P1 | PMO Control **Return Rate (%)** | Likely defect. Counts any change *from* Feedback, Review, Ready to Merge or Final Check, not only into Returned, and misses returns from Done / Closed. The default filter excludes completed tickets, so it shows 0%; errors also show 0%. The manual now says not to use it. **Decision:** fix or remove the card. | `pmo_return_rate_from_issues`, `pmo_control_default_query_params` |
| ☐ | P2 | Time visibility | **Source:** Executive, Planning, Ticket Owner Performance and Time Utilization total time entries without the visibility filter. The rework audit builds rows for individual entries (ID, date, hours), and Data Quality checks whether any time exists. Tickets are still limited to visible ones. **Decision, pending Hadi:** should a **PMO Dashboard** user see all hours on visible tickets, or only those their Redmine role allows? **Server check** with a restricted account. | `planning_time_entry_hours_by_issue`, `time_utilization_entries`, `owner_performance_rework_rows`, `data_quality_logged_issue_ids` |
| ☐ | P3 | Technical Debt tooltips | Say "selected sprint tickets"; code counts debt tickets. | `compute_executive_technical_debt_report`, `executive_technical_debt.html.erb` |
| ☐ | P4 | Three debt definitions | Executive (past due), PMO Control (sprint carry-over), Periodic (due before RSD). Executive beginning debt tests the start date itself. | `executive_debt_open_at`, `sprint_delivery_totals` |
| ☐ | P5 | Return Reason source | Flow Report and QA & Returns use the ticket's current reason for past returns. Flow Report counts return events; QA & Returns counts tickets. | `compute_flow_return_reason_rows`, `qa_return_reason_rows` |
| ☐ | P6 | **Consecutive Returns** name | Counts total returns. | `consecutive_returns_report` |
| ☐ | P7 | Project Health rows | Returned is in no technical, task or milestone row; "Backlog" and "Ongoing" differ from PMO Control. PMO Control's snapshot has no group for the real Ongoing status. | `technical_health_block`, `pmo_open_technical_snapshot` |
| ☐ | P8 | Escaped bug rules | PMO uses source keywords; Performance QA uses exactly **Test Escape**. QA needs one related ticket to score an escape, not to count it for All testers. | `bug_leakage_source?`, `add_bug` |
| ☐ | P9 | Default status filter | Ticket Journey Report, Status Snapshot, Time Utilization and Ticket Original Sprint set none. **Server check:** do they open with open tickets only? | `build_query_from` |
| ☐ | P10 | Delayed High-Priority | Includes unfinished tickets not yet due, and completed tickets with no due date. | `sprint_delivery_priority_delivery_rows` |
| ☐ | P11 | Owner return rate | Numerator and denominator differ; can exceed 100%. | `owner_performance_delivery_row` |
| ☐ | P12 | Time ratios | Period hours compared with whole-ticket estimate and elapsed time. | `compute_time_utilization_report` |
| ☐ | P13 | PMO Control overdue and stopped | Taken from aging data, which drops Ongoing tickets and those without current-owner To-Do history. Likely undercount. The linked lists use other rules: the 60-day link filters by creation date, not owner age. | `compute_pmo_control_report`, `compute_aging_risk_report`, `pmo_control_issue_filter_params` |

### Findings from the second source review

Corrected in the manuals unless marked otherwise.

| ✔ | # | Manual section | Finding | Where to look |
|---|---|---|---|---|
| ☐ | N1 | PMO, Time Utilization | **Out-of-Sprint Time** includes container hours. | `time_utilization.html.erb` |
| ☐ | N2 | PMO, Rules | **Status: open** is silently removed in several views. | `all_status_query_params`, `sprint_delivery_query_params` |
| ☐ | N3 | PMO, PMO Control | Sprint cards may drop completed tickets after **Apply**. **Server check.** | `sprint_delivery_query_filter_active?` |
| ☐ | N4 | PMO, Rules | Filters carry between views. **Server check.** | `_report_tabs.html.erb` |
| ☐ | N5 | PMO, Team Performance and Flow Report | **Ticket Owner Role** defaults to **Developer** in three views. | `prepare_owner_role_filter` |
| ☐ | N6 | 3.2 | For a past As of Date, a ticket due that day and still open is overdue in Live, but not in Ad-Hoc. | `TicketJourneyPerformance.deadline_cutoff` |
| ☐ | N7 | 3.1, 4.5 | A user limited to some time entries may see a low number, not N/A. **Server check.** | `app/controllers/performance_dashboard_controller.rb` |
| ☐ | N8 | 3.3 | The hotfix priority is one exact name, **Immediate/Hot Fix**. **Server check:** confirm the name. | `HOTFIX_PRIORITY` |
| ☐ | N9 | 4.4, 5.4 | A subproject without **View Ad-Hoc Report** is dropped with no error. | `app/controllers/performance_dashboard_controller.rb` |
| ☐ | N10 | 3.7, A.4 | Bug-find credit goes to the bug's author. | `add_bug` |
| ☐ | N11 | 3.7 | The Periodic QA queue includes tickets still waiting at the end date. | `TicketJourneyQaReport#scan` |
| ☐ | N12 | 3.5, A.3 | Effort Variance leaves out overdue tickets and those with unusable data. | `app/models/ticket_journey_performance_time.rb` |
| ☐ | N13 | PMO, Team Member Performance | The default filter also applies to its sprint figures. | `executive_team_performance_query_params` |
| ☐ | N14 | PMO, Executive | Completion uses the closed date only. **Server check:** does a reopened ticket still count? | `executive_completed_items` |
| ☐ | N15 | PMO, Technical Debt | Edge cases for tickets due on the start date or closed on the due date. | `executive_new_debt_issues`, `executive_resolved_debt_items` |
| ☐ | N16 | PMO, Access | PMO permission is not rechecked on subprojects. **Decision:** is this intended? | `lib/ticket_journey/dashboard_scope.rb` |
| ☐ | N17 | 6.2 | Only escalations, pending eligibility, project mismatch or an exact tie hold the lead. **Limit** decides eligibility. | `developer_award.rb`, `render_developer_award` |

## B. Depth of coverage

| Area | Depth | Reviewer action |
|---|---|---|
| Performance Live, Periodic, Ad-Hoc, QA | Source read for labels, population and main rules | Confirm on screen |
| PMO reports | Metrics in [user-manual-pmo-reports.md](user-manual-pmo-reports.md), mainly from the controller. Table sorting, chart details and the Ticket Journey stage columns are summarised. | Check P1–P13 first, then compare one real report per area |
| Developer of the Month | Criteria and workflow | Confirm with the award owner |
| Glossary and examples | Fictional; arithmetic only | Check against team wording |

## C. Source references by section

| ✔ | Manual section | Source files |
|---|---|---|
| ☐ | 1.1–1.3 Navigation | `init.rb`, `config/routes.rb`, `config/locales/en.yml`, `app/views/performance_dashboard/_header.html.erb`, `_tabs.html.erb`, `app/views/ticket_journey/_report_tabs.html.erb` |
| ☐ | 1.4 Access | `init.rb`, `lib/ticket_journey/performance_access.rb`, `db/migrate/` |
| ☐ | 2.1–2.6 Running reports | `app/controllers/performance_dashboard_controller.rb`, `app/views/performance_dashboard/_header.html.erb`, `_ad_hoc_*`, `_qa_filters*`, `assets/javascripts/performance_owner_picker.js` |
| ☐ | 2.7–2.8 Sharing and drill-downs | `app/helpers/performance_dashboard_helper.rb`, `app/views/performance_dashboard/details.html.erb`, `periodic_details.html.erb`, `return_details.html.erb` |
| ☐ | 3.1 Common rules | `lib/ticket_journey/dashboard_scope.rb`, `lib/ticket_journey/performance_access.rb`, `app/models/ticket_journey_performance.rb` |
| ☐ | 3.2 Live Tickets | `app/models/ticket_journey_performance.rb`, `app/views/performance_dashboard/index.html.erb` |
| ☐ | 3.3 Periodic Tickets | `app/models/ticket_journey_periodic_tickets.rb`, `periodic_tickets.html.erb`, [periodic-tickets-spec.md](periodic-tickets-spec.md) |
| ☐ | 3.4 Returns | `lib/ticket_journey/return_count.rb`, `app/models/ticket_journey_performance_returns.rb`, `ticket_journey_periodic_returns.rb`, `returns.html.erb`, [periodic-returns-spec.md](periodic-returns-spec.md) |
| ☐ | 3.5 Live Time | `app/models/ticket_journey_performance_time.rb`, `ticket_journey_work_rework.rb`, `time.html.erb`, `_time_performance.html.erb`, `_owner_time.html.erb`, `_time_difference.html.erb` |
| ☐ | 3.6 Periodic Time | `app/models/ticket_journey_periodic_time.rb`, `_periodic_time_rules.html.erb`, [periodic-time-spec.md](periodic-time-spec.md) |
| ☐ | 3.7 QA / Testers | `app/models/ticket_journey_qa_report.rb`, `ticket_journey_qa_dashboard_summary.rb`, `qa.html.erb`, `_qa_dashboard_summary.html.erb` |
| ☐ | 4 Troubleshooting | All of the above; controller error messages |
| ☐ | 5.1–5.4 Module and permissions | `init.rb`, `lib/ticket_journey/performance_access.rb`, `db/migrate/` |
| ☐ | 5.5–5.7 Corrections and reasons | `app/models/ticket_journey_qa_correction.rb`, `ticket_journey_return_reason_assignment.rb`, `lib/ticket_journey/return_reason_workflow.rb`, `app/views/ticket_journey/_return_history.html.erb`, `_historical_return_reason_form.html.erb` |
| ☐ | 5.8–5.9 Settings and fields | `app/views/settings/`, `lib/ticket_journey/performance_settings.rb`, `working_calendar.rb`, `app/controllers/ticket_journey_controller.rb` |
| ☐ | 5.10 Operations | [deployment.md](deployment.md), `AGENTS.md` |
| ☐ | 6.1 PMO reports | `app/controllers/ticket_journey_controller.rb`, `app/views/ticket_journey/` |
| ☐ | 6.2 Developer of the Month | `lib/ticket_journey/developer_award.rb`, `developer_award_review.rb`, `app/views/performance_dashboard/developer_award.html.erb`, `_award_review.html.erb` |
| ☐ | Appendix A | Models listed for 3.2–3.7 and 6.2 |

## D. Before publishing

- [ ] Capture the screenshots in Appendix C and compare every label.
- [ ] Record the deployed commit.
- [ ] Walk through sections 2, 4 and 5 with a non-administrator account at each detail level.
- [ ] Check one real report's numbers against its drill-down lists.
- [ ] Record Hadi's decision on P2, then finalize the access wording in the PMO manual and section 6.1.
- [ ] Complete every **Server check** in section A. Use a test instance for anything that changes tickets, roles or time entries.
- [ ] Get the open decisions on P1, D9, D10, D11, D14 and N16.
- [ ] Resolve D1–D16, P1–P13 and N1–N17, then remove the draft notice.
