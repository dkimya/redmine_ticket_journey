# Developer of the Month — V10HA implementation register

Source: Hadi's `MP_Developer_of_the_Month_Redmine_Implementation_Handover_V01HA.md` (31 December 2026), the V10HA criteria, and the October and November V10HA provisional executive reports. All 12 business decisions are approved in that handover. Implementation status is separate from business approval and from server acceptance.

**Activation:** First full reporting month after acceptance testing. No effective month chosen yet. The read-only V10HA acceptance preview is not an approved historical snapshot or official result. V01HA remains the default legacy policy while acceptance work continues.

| Decision | Approved requirement | Local implementation status |
|---|---|---|
| DOM-01 | Award 93% Delivery minimum, 100% Delivery/Quality targets; Live Delivery Minimum Threshold 93% | Fixed preview policy, new Live default and labels. Verify/set the existing stored threshold to 93% on the host without silently overriding settings. |
| DOM-02 | Expected Done quality cohort, distinct tickets with ≥4 qualifying total historical returns through RED | Preview gate reuses Periodic Returns Expected, reconciles contributor IDs and distinguishes known failures from incomplete coverage; host parity pending. |
| DOM-03 | No waiver of four-return gate; approved factual corrections only; raw and adjusted evidence | Gate independent from legacy exclusions. Preview rejects writes and never reads legacy decisions. New policy-specific fact correction/QA disposition workflow remains to implement. |
| DOM-04 | True same-gate streak reset by verified successful pass, display only; legacy repeats explicitly labeled | Legacy repeat label clarified; ordered gate-pass evidence and streak display remain to implement. |
| DOM-05 | Historical Net Ticket Age = Periodic Total Actual Done + eligible Pending at RED; exclude On-Hold at RED from added open cohort | Not implemented. Preview Age intentionally Pending, no legacy DTC substitution. |
| DOM-06 | P1/P2/P3/D1/D2 start hierarchy within final CF57 tenure | Not implemented; historical journal replay and validation required. |
| DOM-07 | Deduct union of verified On-Hold intervals; keep Pending days | Not implemented; include interval clipping and same-day tests. |
| DOM-08 | Automatically reconstruct historical owner/status/due date; reconcile, review unresolved discrepancies, revision audit | Not implemented. Ordinary Periodic current-field rules unchanged. |
| DOM-09 | Ali, Hadi or Hoda define developer-specific expected CW; Hadi proposes; Ali approves; capture versions and baseline evidence | Preview uses reconstructed Periodic baseline only. Authorized baseline/proposal/approval persistence and workflow remain to implement. |
| DOM-10 | No additional volume or overall-score cutoffs | Fixed V10HA preview defaults disable both. Legacy settings unchanged. |
| DOM-11 | Rank all complete scores; select eligible only; hold when unresolved could matter; Hadi proposes, Ali approves | Scoring core separates numeric score and independent eligibility gate. Preview has no complete age and cannot present a rank or award. Approval and materiality rules remain to implement. |
| DOM-12 | Native executive dashboard, confidential Review & Resolve and reproducible CSV first; API/MCP later; no native Word export this release | Preview selector, criterion checks and Quality return IDs/coverage in HTML and CSV; legacy report retained. Full historical evidence ledger and executive/approval views remain to implement. |

## Next implementation stages

1. **Historical Age and streak evidence.** Reuse existing authorization/scoped Periodic completion selection. Enumerate historical candidates independent of current owner/due/status; batch fetch relevant journals including changes after RED. Validate configured status IDs (33 To-Do, 34 Pending, 11 On-Hold) and CF57. Reconstruct atomic journal boundaries; detect discontinuities; determine owner at each endpoint. Deduplicate the two cohorts and preserve effective and current due dates with approved planning trail. Apply P1 recorded To-Do, P2 creation in To-Do, P3 owner transfer in To-Do, D1 CF57 assignment/transfer while Pending, D2 documented bypass with contemporaneous/linked scheduling and subsequent accountable work. Evidence gaps remain Pending. Deduct clipped, merged half-open hold date intervals; calculate exact net day mean and coverage, including zero ages. Reconcile against Periodic Total Actual Done/Last Owner DTC and capture ticket/journal IDs. Implement true same-gate streak separately without changing legacy triggers or native Return Count; ambiguous successful pass evidence is unknown.
2. **Baseline, review, approval.** Design append-only, scoped and policy-versioned records (no duplicate custom fields or stored return counters). Authorize the three designated baseline setters, Hadi as proposer and Ali as official approver using explicitly configured user/role identities; don't infer identities from names or general admin status. Capture each developer's approved expected CW, source, setter, scope, period, effective date and revisions. An unreconciled denominator is Pending; a verified reconstructed denominator is provisional only. Preserve raw/approved adjusted Quality and factual corrections, no waiver of a correctly counted return. Freeze approved inputs, policy, result and evidence as one immutable revision; no adjustment to historic approved records in place. Handle exact score/Quality ties and unresolved candidates that could change the result.
3. **Executive output.** Keep the summary compact (comparison rank, name, four criterion values/points, total, eligibility, award status); show reason for failure/pending alongside value, with evidence through authorized drill-downs. Use an expandable ticket-level evidence ledger and matching CSV. Show provisional/official status, approval and source date clearly. Read-only API/MCP and native Word output are not first-release requirements.
4. **Acceptance/activation.** Run on a non-production test Redmine installation with installed plugins; verify permissions, journal replay, contributor/coverage parity, HTML/CSV, approval actions, historical rerun/revision, settings and query performance. Verify independent October/November outputs against matched sources, never use the under-construction award tab as an input to the independent calculation. Set the first full month after acceptance only when the full policy is ready and authorized.

## Independent sample references (not verified against the host)

Both reports were retrieved 30 December 2026 and are explicitly provisional; their Delivery baselines are latest reconstructed Periodic Expected CW rather than frozen plans, and timezone was inferred as UTC. Verify actual configured timezone and source precision before using live results as acceptance evidence.

| Sample | Expected comparison/eligibility | Age census |
|---|---|---|
| October | Comparison rank 1: Alireza 90.09, ineligible (85% Delivery). Provisional leader: Yagnesh 87.46, Pass. | 101 completed + 2 Pending = 103 measured; 1093 gross, 0 deducted, 1093 net days. |
| November | Alireza 97.86 and Mehrdad 90.33 Pass; Saeed 86.42 Ineligible due to one ≥4-return ticket. | 139 completed + 1 Pending = 140 measured; 1 On-Hold excluded; 1797 gross, 204 deducted, 1593 net days. |

The new unit tests use selected source numerators, denominators, published CW/h and age totals from these reports to check scoring arithmetic only; they do not demonstrate journal reconstruction or verify the sample results. Request the referenced confidential ticket evidence ledgers for contributor-level regression if needed. Key fixed examples: #14782 6 days, #14790 zero days, #14647 20 days, #13333 209 − 204 = 5 days, #14760 2 days, #14721 historically Pending 24 days, #14716 excluded On-Hold at November RED. #13333 is Other Done, outside Expected Done Quality, but in Age.

## Local checks and known limitations

- JavaScript: `node --test test/javascript/*.js` — 25 passing, including V10HA policy selection.
- Ruby/Redmine regression tests added for fixed thresholds, score/eligibility separation, distinct four-return gate, sample arithmetic, preview read-only behavior and legacy isolation. Not executed: this workspace lacks Ruby and a configured test Redmine host.
- No production deployment, role grants, schema migration, approved snapshot, or official award has been made. Keep V10HA preview distinct from official activation. Live threshold still needs confirmation in stored settings on the deployment host.
