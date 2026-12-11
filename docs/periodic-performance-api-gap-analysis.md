# Periodic Performance API — Gap Analysis and Recommendations

## 1. Executive summary

**Objective:** Enable browser-independent, read-only retrieval of the Periodic Performance Dashboard for the Developer of the Month report, with consistent Tickets, Returns and Time figures and auditable evidence.

**Recommendation:** Extend the existing Redmine MCP integration and extract a shared reporting service from the dashboard. The dashboard, JSON endpoint and MCP tool should consume the same calculations, authorized dataset and reporting context. The main gaps are API exposure, authorization hardening, normalized results, reproducibility and approved award settings — not a need to rebuild the calculation engine.

| Requirement | Status | Principal gap |
|---|---|---|
| API-01 — Expose dashboard calculations | Partial | Existing calculation models; no unified JSON endpoint, MCP tool or common three-tab snapshot. |
| API-02 — Read-only AI access | Partial | OAuth and MCP write gates exist; reporting scope, credential-wide write denial and journal/descendant authorization need work and validation. |
| API-03 — Report parameters | Partial | Existing range/owner filters; explicit hierarchy, strict API contract, timezone and snapshot metadata missing. |
| API-04 — Owner-level data | Partial | Most metrics and contributor sets exist; event contract, distinct in-period non-merge diagnostic and effective award settings incomplete or missing. |
| API-05 — Auditability | Partial | Existing drill-downs; missing stable API pagination, explicit units/null reasons, versioned settings and reproducible snapshot. |

No requirement is fully supported end-to-end in the reviewed repository. Most underlying metrics are already implemented.

### Evidence and scope

- **[LOCAL]** Source-code verified in the dashboard repository at revision `02818f7`.
- **[UPSTREAM]** Verified in the publicly accessible MCP source or documented upstream behavior; not proof of the installed revision/configuration.
- **[VALIDATE]** Requires a configured non-production Redmine host, source-data reconciliation or a business decision.
- **[PROPOSED]** Recommendation, not implemented.

Authority: supplied Periodic Performance Reporting API requirements (API-01–API-05 and acceptance fixture), `docs/reporting-rules.md`, `docs/periodic-tickets-spec.md`, `docs/periodic-returns-spec.md`, `docs/periodic-time-spec.md`, `docs/deployment.md` and `docs/known-issues.md`. Current code and dedicated specifications take precedence over superseded historical notes. Scope is the Periodic Performance Dashboard, not PMO Control or the separate QA scoring pilot. No existing code or configuration was modified.

## 2. Existing MCP plugin

### 2.1 Architecture and endpoints

[UPSTREAM] The [plugin directory](https://www.redmine.org/plugins/redmine_mcp_plugin) identifies an in-process MCP server using Redmine users, database and permissions, not an external service. Public source requires Redmine 6.1+; dashboard `init.rb` declares 6.0+. Confirm the installed host version.

| Endpoint | Current or proposed behavior |
|---|---|
| `POST /mcp` | Streamable HTTP JSON-RPC: protocol negotiation/initialization as applicable, discovery and tool calls. |
| `GET /mcp`, `DELETE /mcp` | Routed for transport compatibility; upstream architecture describes 405 responses after controller gates, not persistent SSE sessions. |
| `GET /.well-known/oauth-protected-resource` and `/mcp` suffix | Protected-resource metadata and scope discovery. |
| `GET /.well-known/oauth-authorization-server` | OAuth server discovery. |
| `POST /oauth/registration` | Optional dynamic registration when supported and enabled. |
| Core OAuth authorization/token endpoints | Redmine Doorkeeper; derive actual locations from discovery metadata. |
| `GET /api/v1/performance/periodic` | **Missing**; proposed dedicated JSON report. |

Sources: [upstream routes](https://github.com/joaoperfig/redmine_mcp_plugin/blob/main/config/routes.rb), [architecture](https://github.com/joaoperfig/redmine_mcp_plugin/blob/main/ARCHITECTURE.md), [controller](https://github.com/joaoperfig/redmine_mcp_plugin/blob/main/app/controllers/mcp_controller.rb), local `config/routes.rb`.

### 2.2 Tool inventory

[UPSTREAM] The directory listing advertises nine reads and two writes. The reviewed newer upstream registry contains 22 built-in classes:

| Category | Tools | Relevance |
|---|---|---|
| Identity | `whoami` | Caller and effective authentication/server mode. |
| Projects | `list_projects`, `get_project` | Visible project metadata. |
| Issues | `search_issues`, `get_issue` | Raw issue evidence and optional history, not dashboard aggregates. |
| Wiki | `list_wiki_pages`, `get_wiki_page` | Optional reference data, not approved monthly settings. |
| Metadata | `list_enumerations`, `list_statuses`, `list_versions` | Tracker/status/version context. |
| Time | `list_time_entry_activities`, `list_time_entry_fields`, `list_time_entries` | Time evidence, not the dashboard's paired metrics. |
| Principals | `list_users`, `get_group` | Authorized identity lookup. |
| Issue fields | `list_issue_custom_fields` | Write-context field discovery, potentially requiring add/edit permission; unnecessary for reporting. |
| Writes | `create_issue`, `update_issue`, `add_issue_note`, `log_time`, `create_version`, `create_wiki_page` | Must be unavailable to reporting identity. |

The earlier listing includes only identity/project/issue/wiki/enumeration/user reads and issue creation/note addition. Additional time tools, extensions, prompts and resources depend on version. No built-in Periodic report tool is in either inventory. Chaining raw tools or prompts cannot guarantee exact report cohorts, snapshot consistency or permission-safe aggregates.

Sources: [registry](https://github.com/joaoperfig/redmine_mcp_plugin/blob/main/lib/redmine_mcp_plugin/registry.rb) (`built_in`, `register`, `validate_external!`), [upstream README](https://github.com/joaoperfig/redmine_mcp_plugin), directory listing.

### 2.3 Authentication and authorization

[UPSTREAM] Four independently configured modes: OAuth bearer (scoped per user), API key (full role permissions, not narrowed), HTTP Basic, optional browser session with Origin checks. Documented defaults: endpoint disabled; read-only enabled; OAuth/API key enabled; Basic/session disabled. Core REST API enablement is required for non-session modes. `Authenticator#try_oauth2` uses Doorkeeper, checks token accessibility and active user, sets OAuth scope and retains scope metadata. `McpController#authorize_tool_call` and `Tools::Base#run` check write mode and permissions before tool execution. Tool bodies have separate project/record authorization responsibilities. Newer discovery can show role-permitted operations obtainable by scope elevation; actual calls still check scopes. Hiding tools does not alone prevent writes.

Sources: [authenticator](https://github.com/joaoperfig/redmine_mcp_plugin/blob/main/lib/redmine_mcp_plugin/authenticator.rb), [tool base](https://github.com/joaoperfig/redmine_mcp_plugin/blob/main/lib/redmine_mcp_plugin/tools/base.rb), controller and architecture.

[VALIDATE] Confirm installed commit, Redmine/plugin compatibility, enabled modes, global read-only setting, REST enablement, OAuth app/token scopes and actual roles. Inspect discovery metadata, step-up behavior, `whoami` and `tools/list` under intended identity. No server was queried in this review.

### 2.4 Can it be extended?

[UPSTREAM] Yes, newer code has `RedmineMcpPlugin::Registry.register` for external plugins. Tool classes inherit `Tools::Base`, declare input schema, permission and read/write classification and implement a calculation adapter. Registry rejects built-in name collisions and permissions without a known OAuth scope tier; re-registering an external name replaces it on reload.

[PROPOSED] Keep the report and adapter in the dashboard plugin, register conditionally from `init.rb` when a compatible MCP plugin is installed. If installed code lacks extension support, assess upgrade first, otherwise a small pinned integration patch. Do not fork or duplicate formulas. The existing custom `view_performance_dashboard` permission needs an explicit read-tier mapping in the MCP scope registry and core OAuth support; it cannot be assumed to work just by declaring it. Enforce the reporting permission at the service boundary even if the adapter initially declares an existing evidence scope. Verify scope discovery and load order; do not nest a preparation callback.

## 3. Current Periodic Performance implementation

### 3.1 Route, filter and orchestration

[LOCAL] `config/routes.rb` maps `GET /projects/:project_id/performance` to `PerformanceDashboardController#index`; a separate POST handles QA correction. `init.rb` defines `view_performance_dashboard` (read) and `manage_qa_scoring_corrections` separately. There is no dedicated periodic JSON route or explicit API-auth declaration in this controller.

`app/controllers/performance_dashboard_controller.rb:1–73,597–796` handles all Periodic tabs through a common but tab-specific scan. It scopes visible supported-tracker issues created by RED, loads visible fields and scalar journal history in uncached 100-issue batches, resolves selected owners and enriches based on tab. Time additionally includes tickets bearing selected users' booked hours, even with a different or unavailable ticket owner. Separate requests may observe intervening changes.

Data sources: projects, issues, memberships/users, trackers/statuses/priorities, custom values, journal/details, time entries/activities and current plugin settings. Existing mappings: Ticket Owner CF 57, return reason CF 66, Complexity Weight (CW) CF 70. Original Sprint CF 68 is not a new required field. Verify installed mappings; do not create duplicate fields or stored counters.

### 3.2 Tickets

[LOCAL] `app/models/ticket_journey_periodic_tickets.rb:128–221` (`row`, `category`, `delivered?`, `calculate`, `summary`) already provides all requested ticket populations:

| Required group | Existing set and summary key | Definition |
|---|---|---|
| Expected | `expected` | Beginning debt + planned due tickets + assigned hotfixes. |
| Completed expected | `completed` | Expected subset qualifying as delivered. |
| Additional closed | `other` | Qualifying delivery outside expectation. |
| Total closed | `actual` | Completed expected + additional. |
| Carryover | `debt` | Unfinished expectation, not all open tickets. |

Each group has count, summed CW, missing-weight count and underlying rows/issue IDs. Opening snapshot is immediately before RSD. Current ticket owner, due date, CW, priority and current status govern eligibility; closure requires a recorded in-period Done / Closed transition, Done at RED and still Done now. Current Archived, Ongoing and On-Hold are excluded. Current owner is not necessarily assignee or journal actor. `TicketJourneyPerformance.snapshot` (261–298) rewinds status only, not current due/weight. Missing CW is flagged and contributes zero to the known sum; do not imply true weight is zero. Team uses distinct tickets, preserving per-owner Extra/Unplanned classification. This baseline is reconstructed, not frozen.

### 3.3 Returns

[LOCAL] `app/models/ticket_journey_periodic_returns.rb:20–54` uses Tickets completed and actual sets as expected-done and total-done cohorts. `app/models/ticket_journey_performance_returns.rb:94–166` reconstructs and summarizes return events. `lib/ticket_journey/return_count.rb` supplies shared tracker-family classification; native lifetime Return Count is not the Periodic metric.

- First-Time Pass numerator = cohort tickets with zero returns (`returns_0` set), denominator = same closed-ticket cohort; percent unavailable for empty cohort. See `app/views/performance_dashboard/_periodic_return_comparison.html.erb`.
- Total return incidents are qualifying transitions across **full recorded history through RED** of the closed cohort, not just events inside RSD–RED.
- Non-merge classification uses recorded reasons and recognized merge/integration variants. Both incident-average denominators include all returned tickets, including merge-only tickets. Unknown reasons make the adjusted ratio unavailable; known non-merge counts are partial.
- Consecutive returns are accumulated matching counter-key repeats across adjacent qualifying return events, not a continuous status streak; intervening progress does not necessarily reset them. Return both repeat incidents and distinct flagged tickets.
- Event hashes contain journal/journal-detail IDs, timestamp, transition, reason, merge classification and repeat flag. Current attributed owner is in the ticket row. Actual event-time owner, actor and review outcome are not all represented in the event hash. Current reason may be used when recorded history is incomplete.

The distinct in-period non-merge returned-ticket diagnostic is a separate metric. Derive it by filtering authorized events by local period and known non-merge classification, then counting distinct issue IDs. Confirm whether cohort means expected completions, all completions or all in-scope tickets: existing periodic enrichment covers qualifying completions only. Unknown classification requires coverage disclosure, not inclusion as non-merge. Preserve the headline definition.

### 3.4 Time

[LOCAL] `app/models/ticket_journey_periodic_time.rb:41–75,93–157,199–330` and controller `render_periodic_time` (829–897) calculate the requested values:

| Required data | Existing metric / definition |
|---|---|
| Period owner hours | `metrics['total_hours'][:actual]`: visible scoped hours booked to `TimeEntry.user_id`, not entry author/current ticket owner, by inclusive `spent_on` dates. Includes other and excluded paid effort under separate categories. |
| Periodic CW/h | `metrics['efficiency']`: actual rate plus `delivered_weight`, `actual_effort`, `expected_weight`, `planned_effort`, paired contributor rows. Delivered expected CW divided by booked hours on the full eligible expected package, including unfinished work; eligibility requires usable CW, estimate and valid visible hours. |
| Last Owner DTC | `metrics['owner_dtc']`: mean calendar days from first recorded To-Do during closing owner's uninterrupted tenure to qualifying completion. Current owner must equal owner at closure; incomplete history excluded. Same-day zero valid. Cohort is total qualifying deliveries. Rows provide contributor count. |
| Dashboard targets | `TicketJourney::PerformanceSettings.periodic_target`, `WorkingCalendar`, controller `time_daily_hours`: current DTC/priority/last-owner targets, owner share, working calendar and capacity. |
| Team | `aggregate`: pooled DTC, sum CW / sum eligible effort, summed personal hours; never average owner ratios. |

Unlinked entries, invisible issues, unsupported trackers and outside projects are excluded. Ticket cost uses all contributors through RED (including before RSD); personal hours use period work dates. Invalid/missing values, zero denominator or incomplete time permissions can produce unavailable comparisons; known visible coverage is separate. Time mix aggregates issue/user/activity/day evidence rather than raw entry IDs. Backdated logs and current settings can change past runs.

## 4. Detailed API requirements

### API-01 — Shared endpoint and MCP tool

**Partial.** Calculation logic exists; no dedicated API, MCP tool or single execution context. `render_periodic_tickets`, `render_periodic_returns` and `render_periodic_time` are HTML-oriented orchestration.

[PROPOSED] Add `GET /api/v1/performance/periodic` and `get_periodic_performance` backed by one transport-independent service and identical structured data. Read one consistent input dataset/settings bundle; derive all owner and team values. Refactor HTML adapters to use it, preserving existing trends, labels and drill-downs. No browser scraping, per-tab HTTP fan-out or client-side reconstruction.

### API-02 — Read-only and server-side authorization

**Partial; release-blocking security work.**

| Boundary | [LOCAL] verification | Required change |
|---|---|---|
| Base project | `find_project` + `authorize` (controller 1–3,1178). | Resolve ID/identifier through authorized lookup; enforce API reporting permission and scope. |
| Descendants | `performance_project_ids` (1174) uses visible nested-set descendants. | Check reporting/issue-read permission including OAuth scope per descendant; visibility alone is insufficient. |
| Issues | `Issue.visible(User.current)` in scan and page recheck. | Explicit `view_issues` per project and consistent authorized population before totals. |
| Fields | `TicketJourneyPerformance.batch_field_values` (144–166) uses availability/`visible_by?` or overridden native visibility. | Preserve field checks; no hidden-value matching, disclose unavailable CW/owner/reason without values. |
| Journals | `TicketJourneyPeriodicTickets.history_for` (40–66) queries selected details by issue ID without explicit journal visibility. | **Security gap:** verify native journal/detail visibility and constrain history before counting or reconstructing, including post-RED rewind. If hidden history prevents reliable metrics, use unavailable/deny per agreed policy, not false zero. Filtering only event output is insufficient. |
| Time | `TimeEntry.visible(User.current)` and project `view_time_entries` checks in `periodic_time_project_permissions`. | Preserve both; test own-only visibility, missing scopes and partial coverage. No hidden entry counts. |
| Owner identity | Selected owner IDs discovered from visible fields/members and Time logs, then `User.where` resolves names. | Independently authorize owner IDs and principal/display-name visibility; do not expose inaccessible identities through errors. |
| Writes | QA correction has separate POST/permission (336–376); no periodic mutation. | MCP global read-only gates are not credential-wide REST or plugin restrictions. Enforce and test every write path. |

[PROPOSED] Dedicated non-admin account with no write roles anywhere, scoped OAuth app/token with `view_performance_dashboard` and only necessary evidence scopes (normally `view_project`, `view_issues`, `view_time_entries`; `view_private_notes` only with explicit approval and need; avoid collecting notes). Exclude admin, add/edit issue, note, time-log, QA/settings/approval/publish scopes. Do not issue privileged API keys or session credentials to the AI. Restrict reporting-client scope bootstrap and step-up, and enforce a per-client read-operation allowlist if other MCP clients require writes. Enforce same OAuth identity and service policy through JSON API without alternate credential fallback. Use HTTPS and normal revocation/rotation. No privileged service account to bypass caller visibility.

[VALIDATE] Existing dashboard parity for authorized users and restricted-user correctness must both be tested. A previous privileged result may legitimately differ from the restricted report; fix authorization in the shared path rather than leaking data to match it.

### API-03 — Parameter contract

**Partial.** Controller `index` accepts `project_id`, `rsd`, `red`, `as_of`, `owner_ids` (legacy single-owner fallback), with UI defaults. Existing date logic uses `Date.iso8601`, `Date.current`, `in_time_zone` and local end-of-day. Periodic calculations use RED, not a separate historical reference-date freeze.

| API parameter | Proposed validation |
|---|---|
| project_id | Required positive ID or exact identifier; authorized base project. |
| include_subprojects | Strict boolean, default true to match dashboard; false base only. |
| start_date, end_date | Required strict local calendar dates, inclusive; reject malformed, reversed or future values. |
| as_of_date | Required reference date; confirm ordering and semantics. Existing Periodic branch parses reference but calculates with RED and current fields; earlier reference does not rewind those fields. |
| timezone | Resolve host/dashboard request timezone; explicit zone only within agreed rules. Echo effective zone and boundaries; do not silently use UTC. |
| owner_ids | Required nonempty unique positive ID array; bounded size. Reject duplicates/unauthorized IDs uniformly; no implicit owner selection. |

Return normalized filters, authorized scope, timezone and local boundaries, generation timestamp, logic/schema version, report/snapshot ID, baseline kind and reconstruction limitations. Confirm host timezone preference and DST; there is no explicit API timezone handling. Keep time zone within request context, restoring afterward.

### API-04 — Owner and team response contract

**Partial.** Most metrics and contributor sets are already computed, but the response is view-oriented. Missing: normalized event-owner binding/sequence, in-period distinct diagnostic, coverage metadata and approved settings.

[PROPOSED] Contract outline (not a live response):

```text
metadata: effective_filters, local_boundaries, timezone, generated_at,
          report_logic_version, schema_version, report_id, snapshot_id,
          baseline_kind, limitations
owners[]: owner_id, display_name,
  tickets: expected, completed_expected, additional_closed, total_closed,
           carryover, baseline
    each group: count, cw, missing_cw_count, issue_ids or evidence_ref
  returns: expected_cohort, total_closed_cohort,
           in_period_non_merge_returned_ticket_count, diagnostic_cohort
    each cohort: first_pass {numerator, denominator, percent},
                 returned_ticket_count, total_incidents, non_merge_incidents,
                 consecutive_return_incidents, consecutive_return_ticket_count,
                 flagged_issue_ids, unknown_reason_count,
                 event_window, definition, evidence_ref
  return_events: event list or paginated evidence_ref
    event: issue_id, event_id, occurred_at, attributed_owner_id,
           from_status, to_status, reason_or_code, merge_classification,
           counter_key, repeat, sequence, cohort
  time: period_owner_hours, periodic_cw_per_hour,
        eligible_delivered_cw, eligible_owner_hours, last_owner_dtc_days,
        dtc_contributor_count, targets, time_coverage, evidence_ref
team_totals: same applicable metrics using pooled aggregation
award_settings: version, effective_month, approval_status, group_weights,
                criterion_weights, efficiency_benchmarks, age_benchmarks,
                quality_gate, exceptions_policy
```

Event ID should use authorized journal-detail identity; expose journal ID only when permitted. Distinguish attributed current owner from historical event actor and DTC tenure. Intervening review outcome can be derived from available authorized status history only after definition confirmed; no invented event data. Team uses same cohort-specific pooled formulas. Settings can be a separate read call.

### API-05 — Auditability and precision

**Partial.** Existing detail sets link to issue rows, paginated at 100 with page visibility recheck; each request recalculates. Display precision is generally one decimal, efficiency three and daily hours two (`app/helpers/performance_dashboard_helper.rb:91–94,486–487`). No stable report evidence cursor or logic version; no approved monthly award record.

[PROPOSED] Use numeric types at sufficient precision, explicit units (tickets, incidents, CW, hours, days, CW/h, percent), and display precision. Zero = verified zero; undefined/unavailable = null with reason (empty denominator, missing history/weight, permission limited, invalid hours, unknown reason, no approved settings). Where existing dashboard reports known CW/non-merge subtotals, preserve subtotal with partial flag and coverage.

Offer bounded evidence GET and optional MCP tool (`/api/v1/performance/periodic/evidence`, `get_periodic_performance_evidence`). Stable cursor bound to report identity, effective filters, caller, scope, owner/metric and deterministic contributor ID order; it is not a credential. Recheck permissions on every page; reject/expire and regenerate rather than return incompatible pages when scope changes. Provide authorized issue/event/minimal time evidence, not descriptions or unnecessary private notes. Include actual time contributors/IDs as needed to reconcile, with entry visibility. Sanitize errors and never expose hidden counts.

## 5. Historical snapshots and settings

| Gap | Current evidence | Recommendation |
|---|---|---|
| Baseline freeze | [LOCAL] Current owner, due date, CW, priority, exclusions and closure influence reconstructed opening/ending status. | Explicit label reconstructed; separate approved frozen-baseline mode if required. Do not restore old due dates or weights. |
| Three-tab consistency | [LOCAL] Separate scans/settings reads. | One consistent database read view (validate adapter/isolation) or materialized authorized source set across all three calculations. |
| Replay | [LOCAL] Reopens, reassignments, edits, later reasons, backdated/deleted time, mappings and settings can change old results. | A generated report ID identifies a run, not historical truth. Retain immutable normalized inputs/results and provenance when approved; no retroactive freezing of missing values. |
| Effective award policy | [LOCAL] Current settings in `init.rb`, `lib/ticket_journey/performance_settings.rb`, `app/views/settings/_ticket_journey_performance.html.erb` are operational targets and calendar. Only existing plugin migration is QA corrections. No effective-month versioned approved award settings found. | Separate settings source with version, effective month, approval state, group/criterion weights, benchmarks, quality gate and exception policy. Staff-only approval/write workflow. Explicit no-approved-record status. Do not substitute operational targets or QA corrections for approved awards. |
| Completeness | [LOCAL] Missing CW/due/assignment/To-Do/closure, unknown reasons and invalid/time coverage have dashboard diagnostics. | Preserve diagnostics, confirm field/history quality and define scoring-blocking omissions. |

[VALIDATE] Inspect other installed plugins or approved external settings source before creating a model. Absence finding is limited to reviewed repository/upstream. Scores are calculated outside InfoSystem; reporting access cannot approve or publish awards.

## 6. Recommended implementation and files

```text
Dashboard HTML ──────────┐
JSON GET API ────────────┼─ normalized filters + permission policy
MCP read tool ───────────┘            |
                          shared report service
                          authorized batched dataset + settings
                          existing Tickets / Returns / Time models
                                       |
                       shared results / serializer / evidence index
```

1. Extract the controller's common filter/scanning/aggregation logic into a transport-neutral service. Pass authenticated caller, scope, timezone, filters and settings explicitly. Legacy helpers using `User.current` must run in the correct scoped request context, never elevated.
2. Keep one authorized issue universe, current-owner rows for Tickets/Returns, and supplementary booked-user rows for Time without contaminating ticket cohorts. Load requisite journal fields once (including later edits for rewind) and visible time once per batch.
3. Reuse `TicketJourneyPeriodicTickets.calculate`, `TicketJourneyPeriodicReturns.calculate`, `TicketJourneyPeriodicTime.owner_report` and `aggregate`. Move First-Time Pass display arithmetic to a reusable result helper. Preserve return mappings and native counters; skip optional chart work in API without altering metrics.
4. Implement normalized bounded serializer and evidence contract. Shared service called directly in-process by MCP and JSON API; no elevated server account. Both follow same authorization policy.
5. Retain snapshots/settings only after agreed data retention and authority. Ephemeral first release must not promise persistent historical replay or stable later pagination without a retained dataset.

| Component | Existing/proposed files | Planned change |
|---|---|---|
| Dashboard | `app/controllers/performance_dashboard_controller.rb` | Extract common orchestration; maintain three tabs and separate QA action. |
| Models | `app/models/ticket_journey_periodic_tickets.rb`, `ticket_journey_periodic_returns.rb`, `ticket_journey_periodic_time.rb`, `ticket_journey_performance.rb`, `ticket_journey_performance_returns.rb` | Reuse current methods; adapt journal visibility, shared dataset, event/coverage contracts. |
| Shared service (new) | `app/services/ticket_journey/periodic_performance_report.rb`, `periodic_report_filters.rb`, `periodic_report_policy.rb`, `periodic_report_dataset.rb` | Single report context, batching, filters and security. |
| Serializer (new) | `app/serializers/ticket_journey/periodic_performance_serializer.rb` | Numeric fields, units, metadata, evidence. |
| JSON API (new) | `app/controllers/periodic_performance_api_controller.rb`, `config/routes.rb`, `init.rb` | GET report/evidence routes, action permission and native OAuth-only auth. |
| MCP (new) | `lib/ticket_journey/mcp/get_periodic_performance.rb`, optional evidence/settings adapters, `init.rb` | Conditional read tool registration; schema, correct caller propagation. |
| Upstream integration (if needed) | MCP `lib/redmine_mcp_plugin/registry.rb`, `scope_challenge.rb`, `settings.rb`, metadata/controller/tool base seams | Reporting read-tier scope, discovery and restricted-client policy; prefer compatible official extension. |
| Views and settings | `app/helpers/performance_dashboard_helper.rb`, `app/views/performance_dashboard/periodic_*.html.erb` and partials, `lib/ticket_journey/performance_settings.rb`, `working_calendar.rb` | Preserve display, targets, calendar and drill-downs. |
| Settings/snapshot (new, conditional) | `app/models/ticket_journey_award_setting.rb`, `ticket_journey_report_snapshot.rb`, new migrations and staff management services | Effective approved settings, retention, audit and integrity; no duplicate custom fields/counters. |
| Tests/docs | `test/unit/ticket_journey_periodic*_test.rb`, `test/functional/periodic_*_test.rb`, `performance_dashboard_test.rb`, new service/API/MCP/security tests; `docs/reporting-rules.md` and specs | Parity, auth, cross-transport contract, edge cases and documented unchanged definitions. |

New filenames are illustrative, not existing files.

## 7. Risks and acceptance

| Risk | Priority | Mitigation |
|---|---|---|
| Credential can write outside MCP | Critical | Dedicated account/app, no write roles/scopes, client allowlist; direct REST and plugin/admin negative tests. |
| Hidden record leaks through derived totals | Critical | Enforce project/issue/journal/field/time visibility before aggregation, test partial history and own-only time. |
| Historical drift | High | Reconstructed label, captured fixture, optional immutable snapshots; preserve current-value rules. |
| Different metric cohorts/averaging | High | Share models and compare populations; pooled ratios, explicit return event windows and diagnostic cohorts. |
| Unapproved award criteria treated as defaults | High | Approved effective-month settings and explicit missing status. |
| Plugin version/scope/load-order issue | High | Pin compatible installed revision, verify registry and OAuth scope support/reload. |
| Scan memory/latency and large evidence | High | Bounded date/owner size, batch loads, consistent source read, capped pagination, representative test load. |
| Date/zone/permission-change mismatch | High | Resolve effective local boundaries, confirm reference semantics, expire stale evidence and revalidate permissions. |
| Incomplete source history and invalid values | Medium | Null/partial with reasons, contributor review; no invented data. |

### Acceptance fixture and tests

The requirements' captured five-owner fixture provides these expected figures; the original scope/range/reference/zone must be used, but personal names and literal calendar dates are omitted here. **Not locally verified.**

| Check | Expected value |
|---|---|
| Team closures | 139 = 130 completed expected + 9 additional. |
| Team Returns | 53 incidents on expected completions. |
| Owner 1334 | 14/14 expected tickets, 166/166 expected CW, 13/14 First-Time Pass, 2.126 CW/h, 13.2 Last Owner DTC days. |
| Owner 1925 | 14/15 expected tickets, 8/16 expected CW, 4 additional closures totaling 29 CW. |

Compare every selected owner and team across all three tabs on the same captured dataset. Exact count, cohort, issue/event IDs; display metric precision as existing dashboard. If source drifted, use preserved fixture or capture fresh paired dashboard/API/MCP run.

| Acceptance test | Pass condition |
|---|---|
| Browser-free | Scoped read-only OAuth credential calls JSON API and MCP without cookie, identical effective filters and snapshot payload. Invalid/expired/revoked/wrong-scope tokens fail. |
| Write denial | In TEST attempt issue create/update, comment, time entry, settings change, QA disposition, approval/publication through MCP and direct routes; denied and records unchanged. Test global MCP write mode separately to prove credential-specific rejection. |
| Visibility | Hidden subprojects/issues/journals/fields/time and restricted principals do not appear or affect totals; no hidden counts in drill-downs/errors. Incomplete authorized history explicitly unavailable. |
| Errors/empty | Invalid project/owner/date/boolean/zone/array, stale cursor; correct error; zero only when known, undefined null with reason. |
| Historical | Changed owner/current due/CW/status, reopened tickets, later reasons, missing history, backdated time; limitations accurate; frozen replay stable if implemented. |
| Numeric | Merge-only/unknown reasons, distinct in-period repeats, zero hours, missing estimates/weight, cross-owner time, same-day closure, pooled rates/DTC and local midnight/DST. |
| Settings | Approved effective month returns correct version; unapproved/missing explicit; old versions retained; reporting identity cannot write. |
| Compatibility | Full installed-plugin requests, existing dashboard/drill-downs and native Return Count, registry reload and role/scope handling. |

Implementation handoff: versioned API schema, MCP tool definitions, exact read scopes, sanitized request and response, verified parity and negative authorization results.

### Delivery sequence

- Phase 0: confirm installed environment, capture baseline, settle journal visibility, diagnostic cohort, reference semantics and award settings authority.
- Phase 1: shared core and permission-safe dataset, model regression and dashboard parity; no formula changes without approval.
- Phase 2: JSON/MCP adapters, bounded schema, read credential and negative authorization tests; audit and evidence contract.
- Phase 3: approved effective settings and retained snapshots if required; validate external scoring integration.
- Release gates: authorized parity, no unauthorized data/derived counts, all write paths denied, representative load tests, documented limitations.

## 8. Decisions required

1. Confirm installed MCP/Redmine revision and whether upgrading to external registration support is acceptable.
2. Confirm read-only account, permitted projects, evidence scopes and whether other MCP clients require writes.
3. Confirm reference-date semantics: existing RED/current-value reconstruction or separately approved frozen report mode.
4. Confirm effective timezone, descendant default and principal/owner selection policy.
5. Confirm in-period distinct non-merge diagnostic cohort, event attribution and consecutive-return flag rules.
6. Confirm approved settings source, ownership, effective-month versioning, benchmarks, quality gate and exceptions; missing approval must be explicit.
7. Confirm retention/expiry and evidence policy for consistent snapshots.

## 9. Verification performed and outstanding

Requirements, repository source, reporting rules, deployment notes and known issues reviewed. Public MCP source/routes/registry/controller/authenticator/tool base and documentation inspected; actual installed revision, OAuth scopes, permissions and runtime tool list remain unverified. Ruby and configured test Redmine host unavailable locally; no Ruby/runtime tests, database queries, installed MCP calls or deployments performed. Acceptance numbers are targets only.

Run from a configured **test** Redmine root: `bundle exec rake redmine:plugins:test NAME=redmine_ticket_journey RAILS_ENV=test`; also run installed MCP suite and cross-plugin security/request checks. Never test writes on production data. No existing source/configuration or database changed; only this analysis document is added.

**Conclusion:** Adopt the shared in-process report service and existing MCP transport. Reuse current calculation models, strengthen authorization, return consistent auditable results, and separately address award settings and reproducibility before production integration.
