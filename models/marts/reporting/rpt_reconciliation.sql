-- How much does each system see, and how much of it does the other one see too?
-- One row per source system x reconciliation detail, from int_reconciliation__ga4_vs_backend.
-- Dashboard extract. A matched purchase appears twice, once on each side, with the revenue
-- that side recorded: GA4 header purchase_revenue, backend gross revenue. All orders, as in
-- check i8 (week 7), so the figures tie to docs/dbt_notes.md.

with

reconciliation as (

    select * from {{ ref('int_reconciliation__ga4_vs_backend') }}

),

ga4_side as (

    select
        'GA4'                                                  as source_system,
        reconciliation_category,
        reconciliation_detail,
        count(*)                                               as purchases,
        cast(coalesce(sum(ga4_purchase_revenue), 0) as numeric) as revenue_as_recorded
    from reconciliation
    where is_in_ga4
    group by reconciliation_category, reconciliation_detail

),

backend_side as (

    select
        'Backend'                                              as source_system,
        reconciliation_category,
        reconciliation_detail,
        count(*)                                               as purchases,
        cast(coalesce(sum(gross_revenue), 0) as numeric)       as revenue_as_recorded
    from reconciliation
    where is_in_backend
    group by reconciliation_category, reconciliation_detail

),

final as (

    select * from ga4_side
    union all
    select * from backend_side

)

select * from final
