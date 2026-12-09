# Decisions

A short log of design decisions that changed the project's direction. One entry per decision:
context, decision, consequence. Newest at the top.

## 2026-12-09 · main changes only through pull requests that pass lint and a from-scratch build (week 11)

**Context.** Until now correctness was proven on one laptop. A from-scratch build costs 7.56 GiB
against a 100 GiB daily quota. Style was kept by hand.

**Decision.** GitHub Actions lints and builds every pull request into dbt_ci_* with a
least-privilege service account; the incremental models run twice. main is protected by a
ruleset requiring both checks, with no bypass. sqlfluff enforces the week 5 style except alias
alignment. pre-commit runs the lint locally, lint-only. One fixed CI dataset.

**Consequence.** Every change costs one CI run and about 4 minutes; 13 runs fit in a day. A
failing unit test, contract or data test cannot reach main. Alias alignment is not
machine-checked. The service-account key is long-lived and must be rotated by hand. Slim CI and
keyless sign-in are open issues.

## 2026-12-02 · Three kinds of test; a known data problem warns instead of being hidden (week 10)

**Context.** 223 data tests all check built rows. Two plausible logic changes passed every one of
them. Marts are about to be read by a dashboard and a notebook. Five refunds are known to be
wrong, and status events arrive up to 3 days late.

**Decision.** Unit tests on the two models that hold lifecycle, cancellation and refund logic.
Enforced contracts on all nine marts. Singular tests for refund value, refund grounds and legal
transitions. The refund-grounds test warns on the 5 known rows and errors on a sixth. The
transition test does not judge events from the 3 days before the newest load. The two GA4
purchase models became tables.

**Consequence.** The build reports WARN=1 and will until the 5 refunds are fixed at the source.
A mart column cannot be added, renamed or retyped without a yml change. An event more than
3 days late fails the transition test, which is intended. A full build is 4.44 GiB (was 29.10)
and 186 s (was 162). 6 orders were refunded more than they paid (goods value refunded, order
discount ignored); the rule is tested against gross as the spec says, and this is recorded as
a generator limitation.

## 2026-11-26 · Incremental only where volume justifies it; late data handled by a partition lookback and a full-refresh backstop (week 9)

**Context.** Two GA4 models cost about 2.9 GB per full build, and both sources deliver data up to
3 days late (status events: 765 / 723 / 738 at 1, 2 and 3 days; GA4 daily tables: up to 72 hours).

**Decision.** stg_ga4__events and int_ga4__sessions are incremental with insert_overwrite by date
and a 3-day lookback resolved at compile time; sessions add a 5-day buffer for sessions that span
dates. Backend models stay views and tables. Raw orders is snapshotted with the check strategy,
because it has no updated_at.

**Consequence.** The two models process 109 MiB per run. Data later than 3 days is not repaired
until a full refresh, and no test detects it. The 2026-10-27 entry said week 9's lookback
re-derives status once late events land; what does it is that the status models are rebuilt from
all events on every run. Measuring the build showed the larger cost is elsewhere: 29.10 GiB, most
of it tests on two views over the raw sample (week 10 issue).

## 2026-11-19 · Marts keep every order and state their revenue rule (week 8)

**Context.** 27 backend-only orders fall after the reporting period; 428 orders were cancelled; 20 are
in EUR; refunds arrive weeks after the order. 161 of 373 returns are whole-order returns with no line.
1,850 purchase sessions have no add_to_cart event.

**Decision.** `fct_orders` keeps all 5,458 orders and flags the period (2020-11-01 to 2021-01-31 by
order date, project vars). Net revenue = `net_revenue` of orders not cancelled, USD only; refunds are
reported beside it, not netted. `fct_returns` is at returned-line grain, whole-order returns expanded
to their lines. Weeks start Monday: the first order week is 2020-11-02; sessions have a one-day stub
week (2020-10-26). Cohort models store counts and mark complete periods. `funnel_depth` stays a
strict in-order funnel and its limit is documented. `fct_nps` carries `days_in_transit` (shipped to
delivered) beside `days_to_deliver`.

**Consequence.** Row-count tests stay exact against staging. Every revenue figure names its three
filters: 321,733.25 USD net on 5,006 orders. Return rate by category divides lines by lines (650 of
13,374). Line revenue does not sum to order revenue. The closed funnel captures 2,848 of 4,848
purchase sessions, so view to cart (19.7%) is a lower bound. NPS steps from +21.3 to −23.2 above
5 days in transit; the December dip the generator README predicted does not exist.

## 2026-11-15 · Reconciliation compares GA4 header revenue to backend gross, and labels only what the data shows (week 7)

**Context.** GA4 reports two revenue figures per transaction that disagree with each other on 833 of 4,451 (header vs summed lines). 906 purchase events carry no transaction id. The generator knows why 239 GA4 purchases have no order (declined payment); the data does not say.

**Decision.** `int_reconciliation__ga4_vs_backend` has one row per purchase known to either system. The headline revenue comparison is GA4 header `purchase_revenue` vs backend `gross_revenue`; the line-level gap is a flag. Each matched order gets one primary `revenue_delta_reason`. GA4-only rows are split by what is observable (no backend order / unidentified / placeholder); `_ga4_only_ids.csv` checks the result and is never an input. Customers are stitched cookie to customer through `int_backend__customer_identity_map`; a cookie is a browser, not a person.

**Consequence.** 6,603 rows: 4,212 matched, 239 + 456 + 450 GA4-only, 1,246 backend-only, adding up to both sources' totals (tested). Matched orders agree on gross on every order; the net gap of 4,588.13 (1.6%) is entirely backend discount. The week 5 warn-level relationships tests are replaced by error-level ones and the build has no warnings. Week 8's marts read status, customer and reconciliation category from intermediate and add no logic of their own.

## 2026-11-10 · GA4 staging keeps every event, models only identified purchases, and is the one table in the staging layer (week 6)

**Context.** The GA4 export has no primary key, 906 purchase events with no usable
transaction id (883 `(not set)`, 23 NULL; 448 of them empty placeholders), 335 duplicate
purchase events on 326 transactions, and 4.3 M rows across 92 daily shards in a public
project, behind a 100 GiB/day quota. GA4 also disagrees with itself on money: header
revenue differs from the sum of line revenue on 833 of 4,451 transactions, and
`item_revenue` is not `price × quantity` on 1,072 lines.

**Decision.** `stg_ga4__events` stages every raw event once (4,295,584 = raw) with a
surrogate `event_key` verified unique on seven columns, as a partitioned, clustered table
against the folder-level view rule. Purchases are modelled only where a transaction id
exists, deduplicated to the first event, with the duplicate count kept as a column; the
unidentified events stay in `stg_ga4__events` with a NULL id. Both GA4 line revenues are
exposed (`gross_line_amount`, `net_line_amount`) under the same names as the backend's;
staging picks neither. Header `purchase_revenue` is kept as reported.

**Consequence.** Week 7 reads the GA4-only bucket from `stg_ga4__events` rather than a
filter it has to reinvent, and inherits a documented, measured list of reasons GA4 and
the backend will not reconcile: duplicates, unidentified purchases, header-vs-lines
disagreement, net-vs-gross lines, plus the generated discounts. Week 9's incremental
model inherits the partition. Every exclusion has a count in `docs/staging_checks.sql`.

## 2026-11-07 · Staging fixes what it can and flags what it cannot (week 5)

**Context.** Six of the planned data problems (`domain_spec.md` section 7) are assigned to staging. Some have a correct answer at row level; others need another table or a business decision to resolve.

**Decision.** Staging resolves the row-level problems with one expression and one guarding test each: duplicate customers (dedup on cookie, keep earliest), mixed timestamp formats (`parse_mixed_timestamp` macro), the `ship_country` rename (coalesce), the consent string (cast to BOOL, NULL kept) and the category breadcrumb (seed override). Problems that need context are flagged, not fixed: the 20 EUR orders (`has_currency_mismatch`; staging does not know an exchange rate and multi-currency is out of scope) and late-arriving events (`is_late_arriving`; Week 9's lookback window). Bad refunds and the revenue gaps pass through untouched for Weeks 7 and 10. Staging reads one source per model and never joins; the one `ref()` is to the category seed.

**Consequence.** Every problem has exactly one place where it is handled and a test that fails if that handling is removed. Downstream models never cast, dedup or parse. The customer dedup has a visible cost: 7 orders and 5 NPS surveys point at a removed duplicate id, reported by warn-severity `relationships` tests until Week 7's stitching, and these are the only warnings in a green build.

## 2026-11-05 · Product category is a curated seed, not the GA4 breadcrumb (week 5)

**Context.** GA4's `item_category` is the navigation path the shopper came through, not a product taxonomy: the same SKU appears under `Home/Apparel/Men's / Unisex/`, `New`, `Sale`, `Campus Collection` and an empty string. The generator kept the modal raw value per SKU, which left navigation labels, audience segments and pricing states mixed in with real categories.

**Decision.** `stg_backend__products` maps the raw value to one canonical category through the `product_category_overrides` seed (raw-value rows for the bulk, per-SKU rows for the cases a value cannot settle; per-SKU wins). The list is Apparel, Drinkware, Bags, Accessories, Stationery, Lifestyle, Gift Cards and Other (Electronics was considered and dropped: one SKU, folded into Accessories). The rule: a category is what the product is, one per product, the thing margin is reported by. Audience segments (Men's, Women's, Kids), pricing and time states (New, Sale, Clearance), collections and attributes (Campus Collection, Eco-Friendly) and catch-all shop sections (Small Goods, Uncategorized Items) are not categories. Office merges into Stationery. Gift Cards stays separate because it has no cost of goods and no returns. The raw value is kept beside the canonical one as `raw_category`.

**Consequence.** `dim_products` and every margin and return-rate breakdown use one stable category per SKU, with an `accepted_values` test on the list. The mapping is reference data a human maintains in version control, visible in a pull request, rather than logic buried in SQL. Anything the seed does not cover lands in Other, and the share of Other is the health check for the seed. If segments or sale state are ever needed analytically, they become separate attributes, not category values.

## 2026-10-27 · Order status is derived from status events, never stored on the order (week 3)

**Context.** The generator will deliver status events late (`loaded_at` 1-3 days after `event_timestamp` for ~10% of events). A `status` column on `orders` would disagree with the event history as soon as an event arrived late, and there would be no way to say what an order's status was on a given date.

**Decision.** `orders` carries no status column. An order's status at time T is the state of its latest status event with `event_timestamp` ≤ T; its current status is its latest event overall. Allowed and illegal transitions are listed in `domain_spec.md` section 4. Cancellation and return reasons live on the event (`reason`), not on the order.

**Consequence.** Late events are a modelling problem with a correct answer, not a data corruption: Week 9's incremental lookback window re-derives status once they land. Week 10's singular tests check the illegal transitions directly. `fct_orders` (Week 8) gets a denormalised `current_status` computed from events, which is the only place a status column appears.

## 2026-10-18 · Fennmark is a direct-to-consumer merchandise brand, not a car-rental company (week 2)

**Context.** The v1 plan mapped the GA4 sample's ecommerce events onto a car-rental booking flow. Exploring the data in week 2 showed the mapping was thin: GA4 has no dates, branches or vehicles anywhere, the join to a rental backend would have been invented, and funnel steps were being renamed by storytelling. The sample is the Google Merchandise Store's own export.

**Decision.** Model the data as what it is. Fennmark is a D2C merchandise and apparel brand; GA4 is its web-behaviour source, unchanged; the generated backend is the order system behind that website, seeded from GA4 purchases (`ecommerce.transaction_id` = `orders.order_id`) and enriched with what the website cannot see: order lifecycle, returns, refunds, NPS, cost and margin, marketing spend.

**Consequence.** The join between sources is real, so GA4-versus-backend reconciliation becomes a feature of the project rather than a wart. Lifecycle, cancellation and NPS modelling carry over with renamed tables. Rental-specific metrics (stations, pick-up and return dates, no-shows) are dropped. Plan v2 records the change.
