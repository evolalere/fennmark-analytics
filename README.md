# Fennmark Analytics

[![CI](https://github.com/evolalere/fennmark-analytics/actions/workflows/ci.yml/badge.svg?event=pull_request)](https://github.com/evolalere/fennmark-analytics/actions/workflows/ci.yml)

End-to-end analytics for a direct-to-consumer merchandise and apparel brand: Google's public GA4
e-commerce sample joined to a generated, deliberately messy order backend, modelled with dbt on
BigQuery, tested, and reconciled source against source.

**Status:** Phase 3, week 10 of 16: unit tests, contracts and business-rule tests. A full build is PASS=261 WARN=1.
The one warning is deliberate: five refunds planted on orders that were never cancelled or returned,
kept visible by a test that warns on them and fails on a sixth.

**Stack:** BigQuery, dbt 1.12, Python (pandas, Faker), GitHub Actions, Tableau Public

> The backend is generated and seeded from the public GA4 sample; nothing here is real company
> data. The value is in the modelling, testing and reconciliation, not in the data being real.

## What's here

| Layer | What | Where |
| --- | --- | --- |
| Source: GA4 | Google Merchandise Store events, 2020-11-01 .. 2021-01-31 (4.3 M events, public) | `bigquery-public-data.ga4_obfuscated_sample_ecommerce` |
| Source: backend | 10 tables behind those events (orders, lifecycle, returns, refunds, NPS, spend, A/B test) with 11 injected data problems | `generator/` |
| Staging | One model per raw table: rename, cast, dedup, parse; every key tested | `models/staging/backend/` |
| Intermediate | Four models - sessions, order status history, customer stitching and GA4-vs-backend reconciliation built and tested | `models/intermediate/` |
| Marts | Nine models - customers, products, order_items, orders, repeat purchases, retention_cohorts, nps, returns and sesssions | `models/marts/` |
| Seed | Canonical product category, mapped from GA4's navigation breadcrumbs | `seeds/product_category_overrides.csv` |
| Macro | `parse_mixed_timestamp`: two string formats to one UTC timestamp | `macros/` |

## Docs

- [Domain spec](docs/domain_spec.md) — entities, order lifecycle, planned data problems, experiment design
- [Decisions](docs/decisions.md) — the design choices that changed direction, newest first
- [Generator README](generator/README.md) — column-level schemas, how to run, problem ledger (targets vs achieved)
- [dbt notes](docs/dbt_notes.md) — staging conventions, freshness, reconciliation checks
- [GA4 exploration notes](docs/ga4_notes.md) and [queries](docs/ga4_queries.sql)
