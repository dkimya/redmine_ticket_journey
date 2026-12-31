# Developer of the Month — V10HA gap analysis and proposed implementation

**Review date:** 31 December 2026

**Status:** Proposed for Hadi's business confirmation; not implemented or approved.

**Scope:** Native Redmine Developer of the Month report, its Periodic sources, and future report/API access.

## 1. Recommendation

Adopt V10HA as the proposed target business specification. Retain the native, deterministic award engine and the existing confidential Review & Resolve workflow. Use Hadi's independent MCP/Periodic-based Word-report process as an independent reconciliation and acceptance reference, not as a second permanent production calculation engine. Do not change the ordinary Periodic Tickets, Returns or Time calculations to make an award match. Keep existing results labeled provisional until the applicable rules, baseline, data coverage and award decision are approved.

This is a source review, not a validation of the deployed server or a recalculation of an actual award. No code, database, settings, permissions or historical results are changed by this document.

### Sources

- Hadi's `Developer_of_the_Month_Quantitative_Criteria_V10HA.md`, especially sections 1–3 (data, scoring, historical age and eligibility) and section 4 (evidence and Word presentation).
- Hadi's `MP_Developer_of_the_Month_Quantitative_Executive_Report_V10HA.docx`, pages 1–4.
- Current repository: [reporting rules](reporting-rules.md), [deployment](deployment.md), [known issues](known-issues.md), [scoring](../lib/ticket_journey/developer_award.rb), [review and evidence](../lib/ticket_journey/developer_award_review.rb), [award and Periodic controller](../app/controllers/performance_dashboard_controller.rb), [Periodic Time](../app/models/ticket_journey_periodic_time.rb), and [review decisions](../app/models/ticket_journey_award_decision.rb).

## 2. Scoring and award eligibility

| Criterion | Current native defaults (V01HA) | Proposed V10HA | Assessment |
|---|---|---|---|
| Delivery, 40 pts | Completed expected CW / expected CW; 90% attainment target; 60% minimum | Same formula, capped at 40 points; 100% target; ≥93% minimum | Formula supported; defaults and versioned policy need updating |
| Quality, 30 pts | First-time pass / completed expected tickets; 90% target; 70% minimum | First-time pass / eligible delivered Periodic Returns tickets; 100% target; ≥60% minimum AND zero unique cohort tickets with ≥4 total returns | Ratio supported; cohort parity and new independent gate need verification/implementation |
| Efficiency, 20 pts | Periodic CW/h / 1.50, capped at 20 points; ≥1.00 CW/h | Same | Supported in principle; reconcile exact Periodic coverage and precision |
| Ticket Age, 10 pts | 10 / mean Last Owner DTC, capped at 10 points; ≤20 calendar days | 10 / mean Net Ticket Age, capped at 10 points; ≤20 calendar days | Material new metric; not a simple threshold change |

The four weights stay 40/30/20/10. Use unrounded source values for thresholds and ranks, then display total points to two decimals. A verified zero-day average earns 10 points only on a complete, nonempty cohort. Empty/unknown denominators or incomplete evidence remain Pending. A verified eligibility breach takes precedence over unknown checks; a verified Quality return-limit breach should fail eligibility independently of whether the Quality ratio or Age score is available. A developer may have a complete comparison score while being ineligible or having a pending eligibility check.

These defaults describe repository code, not necessarily the currently configured production settings. Existing settings and historical decisions must not be silently overwritten. Confirm and version any new policy explicitly, including the effective month.

## 3. Independently reviewable business decisions

All decisions below are **Pending**. For each reference, Hadi may respond Approve / Reject / Discuss and add an explanation. The proposed technical treatment is not an assertion of a newly approved business rule.

| ID | Current behavior / gap | Proposed behavior and business impact | Priority | Question for Hadi | Decision |
|---|---|---|---|---|---|
| DOM-01 | V01HA defaults differ for Delivery and Quality; settings are configurable. | Adopt V10HA targets and minimums for an explicitly effective policy version, without changing previously approved months. | High | Confirm 100% targets, 93% Delivery and 60% Quality minimums, and the first effective reporting month. | Pending |
| DOM-02 | Quality uses the completed-expected Returns cohort. Existing code escalates ≥4 returns but has no independent zero-ticket gate. | Count distinct qualifying tickets with ≥4 total returns in the same verified Periodic Quality cohort. A verified breach fails eligibility; zero requires complete evidence. Preserve raw return counts. | Critical | Confirm the intended Quality cohort is Periodic Returns Expected (completed expected tickets), and whether the count uses qualifying lifetime return history through RED, not just incidents within the month. | Pending |
| DOM-03 | Review & Resolve supports accepting or excluding Quality tickets; excluding changes the adjusted numerator and denominator. | Keep raw and adjusted evidence side by side. By default treat the new raw ≥4-return gate as non-waivable unless an explicitly approved exception policy exists. Accepting a review must not silently clear a breach. | Critical | Is the zero-ticket gate absolute, or may authorized QA disposition exempt non-developer-caused returns (e.g., data/environment, false QA pass, merge conflict)? If allowed, specify whether the exception changes the gate, Quality ratio, or both and which owner is accountable. | Pending |
| DOM-04 | QA uses ≥3 total or ≥2 accumulated consecutive repeats for flags; ≥4 total or ≥3 repeats escalate. Existing repeat definition is accumulated, not a resettable streak. | Retain the existing counting semantics until explicitly reconciled with V10HA's streak wording. Do not change native Return Count or Periodic Returns as a side effect. | High | Does 'consecutive returns' mean an uninterrupted streak that resets after a successful cycle, or the existing accumulated repeat metric? | Pending |
| DOM-05 | Current Age is mean completed-ticket Last Owner DTC. Missing DTC can be explicitly excluded for award coverage. | Build award-only Net Ticket Age from qualifying Total Actual Done (including applicable Other Done) plus distinct historical due-in-month Pending tickets at RED; preserve the completed-row reconciliation and deduplication rules. Incomplete membership/start/hold evidence leaves Age Pending, not silently removed. | Critical | Confirm the new completed + Pending cohort, exclusion of other open statuses and On-Hold at RED, and whether manual Age exclusions are ever permitted under the complete-cohort requirement. | Pending |
| DOM-06 | Native Periodic history derives recorded To-Do and a limited inferred reassignment anchor; it is not V10HA's full start hierarchy. | Replay journals by timestamp and stable ID, treating same-journal changes atomically. Apply P1 → P2 → P3 → D1 (CF57 change while Pending 34) → D2 (documented bypass of To-Do); use uninterrupted owner tenure. Never use Assignee as Ticket Owner. | Critical | Confirm D1 remains Pending (34) only, and identify the authoritative evidence/approval source for D2 scheduling commitments and work evidence. No addition of In Progress or other states without explicit approval. | Pending |
| DOM-07 | Last Owner DTC includes elapsed time; no historical hold deduction. | For included tickets deduct the union of verified On-Hold (11) intervals clipped to the selected tenure/start/end, using calendar-day half-open intervals. Retain Pending time; release alone does not create a new start. | High | Confirm only actual On-Hold status suspends age, including the specified same-day/overlapping hold treatment. | Pending |
| DOM-08 | Standard Periodic uses current configured due dates, current CW and current CF57 attribution; historical reruns can change. | Preserve those standard dashboard rules. For award Age only, reconstruct status, owner and approved effective due date at completion/RED with complete journals or approved snapshots. Reconcile the completed IDs/attribution against Periodic; report mismatches Pending. | Critical | Confirm the historical award-only treatment, the planning approval evidence and the process for correcting a past month. How should a discrepancy between endpoint owner and Periodic current owner be resolved? | Pending |
| DOM-09 | A frozen approved monthly Delivery baseline and an official award snapshot do not exist. Current settings/fields affect reruns. | Introduce explicitly versioned approved baseline/decision records; retain current values as required by standard reporting, distinguish verified/provisional inputs, capture source date and scope, and preserve revisions. | Critical | Who owns baseline approval, when is it frozen, what constitutes an approved change, and may reconstructed verified denominators support provisional comparisons? Confirm whether CW is fixed in award baselines by explicit approval. | Pending |
| DOM-10 | Optional minimum completed-ticket count and overall score are configurable, both default disabled. | Preserve the option. Consider an agreed minimum count or CW threshold so low-volume perfect results do not dominate; test historical sensitivity before assigning a number. No invented threshold. | High | Should V10HA use a minimum workload or overall points requirement? If yes, specify measure, threshold and treatment of low-volume cases. | Pending |
| DOM-11 | Complete score ranking includes ineligible developers; ties use Quality; exact ties share rank. Current selection conservatively holds for any Pending candidate or unresolved escalation. | Separate comparison rank, eligibility, provisional leader and official award. Only passing candidates can lead. Hold unresolved QA/Pending when it could affect eligibility/outcome, or conservatively hold when effect cannot be proven. Require independent authorized sign-off. | High | Confirm the detailed Markdown rule (rank all comparable complete scores) versus the executive overview's shorthand 'rank eligible developers'; who can sign off, and what is sufficient to prove a pending candidate cannot affect the leader? | Pending |
| DOM-12 | Native report and CSV already share Periodic modules, including role and project-scope checks. No approved V10HA evidence API or Word generator. | Retain shared Dashboard-enabled project scope, authorized source levels, issue/field/time visibility and confidential award permissions. Provide read-only source API/MCP and reproducible CSV/evidence export; Word report generated from verified server data or an independent Periodic export. | High | Confirm the desired final delivery: native dashboard plus read-only API/MCP and optional Word export; confirm authorized recipients and whether independent validation should continue omitting the award tab. | Pending |

## 4. Technical implementation approach

1. **Policy/scoring:** extend `TicketJourney::DeveloperAward` with an explicit policy version, separate independent eligibility checks from normalized scores, preserve exact threshold comparisons, and retain original plus adjusted values. Confirm application of existing configured settings before introducing any new defaults. Keep existing behavior available for historical provisional comparisons where appropriate.
2. **Quality:** extend `DeveloperAwardReview` using the existing Periodic Returns expected cohort and incident history. Record qualifying ticket IDs/counts, completeness and QA dispositions; distinguish raw gate from any independently approved adjustment. Do not alter source journals or native Return Count. Carry prior decisions forward only under an explicitly compatible policy; invalidate stale/incompatible decisions.
3. **Age:** propose a dedicated award-only Net Ticket Age service, reusing Periodic Total Actual Done and DTC evidence rather than building a parallel completion rule. Historical Pending discovery must not be limited to current owner/due/status filters. Use a permission-checked candidate census (or approved snapshot) including changes after RED for reconstructing earlier state. Prefer batched journal/detail loading and stable event ordering; avoid N+1 queries and profile before adding any index. Resolve status/owner and verify CF57/33/34/11 mappings on the host. Preserve current standard due dates, CW values and native reporting behavior. D2 evidence cannot be inferred from a due date, time entry or later edit alone.
4. **Evidence ledger:** retain per-ticket cohort/owner at endpoint/current state, effective/current due dates and revision evidence, start/endpoint journal IDs, DTC reconciliation, clipped/merged hold intervals, retained Pending time, gross/hold/net days, exclusions/unresolved reasons. Reconcile distinct IDs/counts, measured coverage and total days before scoring; expose only authorized ticket details. Don't treat hidden/unavailable journals as evidence of zero.
5. **Baseline and review:** define explicit monthly policy/baseline version, roster/scope, as-of date and timezone, source retrieval/version, and approval metadata. Keep append-only permitted review decisions and an independently approved official result. Any revision must preserve the prior record; do not introduce duplicate custom fields or stored return counters. New persistence/schema, if needed, requires a separate design and test plan.
6. **Presentation and integrations:** reuse the current native dashboard, CSV and Review & Resolve, adding per-check results, evidence and version labels. Reuse shared authorized calculations for read-only Periodic API/MCP outputs; use these to deliver independently reproducible inputs rather than asking an AI to infer missing data. Keep Hadi's independent Word report process on allowed MCP/Periodic sources only (not the under-construction award report). A future native Word export is a separate optional deliverable.

## 5. Implementation sequence and acceptance gates

| Phase | Work | Exit criteria |
|---|---|---|
| 0 | Business decisions and policy reconciliation | DOM-01–12 disposition recorded; exact source cohorts, governance and policy effective date agreed |
| 1 | Versioned scoring and Quality gate | Boundary/coverage tests; raw/adjusted distinction; exact return counts; compatible QA handling; no standard Periodic changes |
| 2 | Historical Net Ticket Age | Complete historical Pending census; start hierarchy, ownership/status reconstruction and hold ledger; regression cases and contributor reconciliation |
| 3 | Baseline and official sign-off | Verified period baseline, authorized versioned decisions, reproducible output and explicit official/provisional status |
| 4 | Integration and validation | Compare native results independently to allowed Periodic evidence and Hadi's report; verify access, exports, performance and UI; optional read-only MCP/API and Word format delivered only if confirmed |

### Required regression cases (from V10HA)

| Case | Expected result |
|---|---|
| Scoring example | 90% Delivery, 80% Quality, 1.20 CW/h, 12.5 days → 84.00 points, Ineligible due to Delivery |
| Inclusive boundaries | 93% Delivery, 60% Quality, 1.00 CW/h and exactly 20 days pass numerical checks, subject to the independent Quality gate and complete evidence |
| Quality threshold | One ticket with 4 returns fails the raw gate; 3 does not by itself fail. Count unique ticket IDs, not return incidents; unknown coverage without verified breach stays Pending. |
| Partial data | Verified breach plus missing score → Ineligible, incomplete total Pending; incomplete eligibility with complete score permits comparison rank but not selection. |
| P2/P3 | #14782 and #14790 → 6 and 0 days; #14647 → 20 days (fixed evidence fixtures) |
| D1 / hold | #13333 → 209 gross − 204 hold = 5 net days |
| D2 | #14760 → 2 net days with approved evidence; unsupported D2 remains Pending |
| Historical Pending / On-Hold | #14721 remains in November for 24 days despite later reschedule; #14716 excluded because On-Hold at RED |
| Interval edges | Multiple, overlapping, adjacent, prior-owner and same-day holds; clip before union; Pending remains chargeable; later completion does not change historical RED endpoint |
| Mixed cohort / missingness | 6, 12, 24 days → mean 14 and 100/14 Age points. Empty or incomplete cohort stays Pending; complete zero mean earns 10 points. |
| Fixed November fixture | 140 eligible distinct rows; 1,797 gross, 204 hold, 1,593 net days (mean 11.378571… days). Fixture only; live November must be independently rebuilt. |

Add synthetic journal and permission cases for atomic owner/status changes, first To-Do in tenure, transfers while On-Hold, missing journals, contradictory ownership, changed dates after RED, and unauthorized evidence. Test current settings compatibility, read-only versus management roles, confidential scope, CSV/evidence parity, stale resolution handling, exact ties and regression in existing Periodic tabs. Verify the test suite on a configured **test** Redmine root (`bundle exec rake redmine:plugins:test NAME=redmine_ticket_journey RAILS_ENV=test`), never against production data. Check actual web requests, presentation and performance before release. `git diff --check` is a source check only.

## 6. Review outcome

V10HA is a strong target specification because it explicitly separates the score from eligibility, defines historical age and evidence, and requires independent approval. The main engineering effort is historical cohort/age reconstruction and baseline governance, not the four weighted formulas. Do not deploy V10HA thresholds or claim V10HA compliance until the above decisions and planned acceptance gates have been addressed.
