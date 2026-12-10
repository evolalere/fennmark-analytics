-- Week 12 checks: the dashboard extracts.

-- d1 · before building: every column the rpt_ models read exists. Expect no rows.
with needed as (

    select 'dbt_dev_marts' as dataset_name, 'fct_sessions' as table_name, column_name
    from unnest([
        'device_category', 'funnel_depth', 'has_view_item', 'has_add_to_cart',
        'has_begin_checkout', 'has_purchase'
    ]) as column_name
    union all
    select 'dbt_dev_marts', 'fct_orders', column_name
    from unnest([
        'order_id', 'order_week', 'channel', 'is_cancelled', 'is_delivered',
        'reconciliation_category', 'has_currency_mismatch', 'net_revenue', 'refunded_amount',
        'is_in_reporting_period'
    ]) as column_name
    union all
    select 'dbt_dev_marts', 'fct_returns', column_name
    from unnest(['order_id', 'return_line_number']) as column_name
    union all
    select 'dbt_dev_marts', 'agg_repeat_purchase_cohorts', column_name
    from unnest([
        'cohort_week', 'weeks_since_first_order', 'cohort_size', 'active_customers'
    ]) as column_name
    union all
    select 'dbt_dev_marts', 'agg_retention_cohorts', column_name
    from unnest([
        'cohort_week', 'weeks_since_first_session', 'cohort_size', 'active_visitors'
    ]) as column_name
    union all
    select 'dbt_dev_intermediate', 'int_reconciliation__ga4_vs_backend', column_name
    from unnest([
        'reconciliation_category', 'reconciliation_detail', 'is_in_ga4', 'is_in_backend',
        'ga4_purchase_revenue', 'gross_revenue'
    ]) as column_name

),

existing as (

    select 'dbt_dev_marts' as dataset_name, table_name, column_name
    from dbt_dev_marts.INFORMATION_SCHEMA.COLUMNS
    union all
    select 'dbt_dev_intermediate' as dataset_name, table_name, column_name
    from dbt_dev_intermediate.INFORMATION_SCHEMA.COLUMNS

)

select needed.*
from needed
left join existing
    on needed.dataset_name = existing.dataset_name
    and needed.table_name = existing.table_name
    and needed.column_name = existing.column_name
where existing.column_name is null;

-- d2 · rpt_funnel_by_device: 12 rows, the week 8 funnel (m11)
select *
from dbt_dev_marts.rpt_funnel_by_device
order by device_category, step_number;

-- d3 · rpt_orders_weekly_by_channel: totals by channel, then the number of rows
select
    channel,
    sum(orders_placed)                                              as orders_placed,
    sum(orders_cancelled)                                           as orders_cancelled,
    sum(orders_delivered)                                           as orders_delivered,
    sum(orders_with_return_request)                                 as orders_with_return_request,
    sum(orders_ga4_missed)                                          as orders_ga4_missed,
    sum(net_revenue_usd)                                            as net_revenue_usd,
    sum(refunded_usd)                                               as refunded_usd,
    round(safe_divide(sum(orders_cancelled), sum(orders_placed)), 4) as cancellation_rate,
    round(safe_divide(sum(orders_with_return_request), sum(orders_delivered)), 4) as return_rate
from dbt_dev_marts.rpt_orders_weekly_by_channel
group by channel
order by orders_placed desc;

select count(*) as week_channel_rows
from dbt_dev_marts.rpt_orders_weekly_by_channel;

-- d4 · rpt_cohorts: shape per cohort type, then the pooled rate per week since first
select
    cohort_type,
    count(*)                                                        as cells,
    count(distinct cohort_week)                                     as cohort_weeks,
    countif(active_count = 0)                                       as cells_with_nobody_active,
    sum(if(weeks_since_first = 0, cohort_size, 0))                  as cohort_members
from dbt_dev_marts.rpt_cohorts
group by cohort_type
order by cohort_type;

select
    cohort_type,
    weeks_since_first,
    count(*)                                                        as cohorts,
    sum(cohort_size)                                                as cohort_members,
    sum(active_count)                                               as active,
    round(safe_divide(sum(active_count), sum(cohort_size)), 4)      as pooled_rate
from dbt_dev_marts.rpt_cohorts
where weeks_since_first between 1 and 4
group by cohort_type, weeks_since_first
order by cohort_type, weeks_since_first;

-- d5 · rpt_reconciliation: 6 rows, the week 7 result (i8) seen from each side
select *
from dbt_dev_marts.rpt_reconciliation
order by source_system desc, reconciliation_detail;
