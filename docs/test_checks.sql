-- t1 · bytes of one full build. Replace the two times with the first and last time (UTC) in the dbt log
select
    count(*)                                                    as jobs,
    round(sum(total_bytes_processed) / pow(1024, 3), 2)         as gib_processed
from `region-us`.INFORMATION_SCHEMA.JOBS_BY_PROJECT
where parent_job_id is null
    and creation_time between timestamp '2026-11-28 20:10:00' and timestamp '2026-11-28 20:13:00';

-- t1b · the same build by dbt node: where the bytes go now
select
    regexp_extract(query, r'"node_id": "([^"]+)"')              as node_id,
    count(*)                                                    as jobs,
    round(sum(total_bytes_processed) / pow(1024, 3), 2)         as gib_processed
from `region-us`.INFORMATION_SCHEMA.JOBS_BY_PROJECT
where parent_job_id is null
    and creation_time between timestamp '2026-11-28 20:10:00' and timestamp '2026-11-28 20:13:00'
group by node_id
order by gib_processed desc
limit 10;

-- t2 · the two GA4 purchase models after they became tables: 4,451 / 335 / 13,218 / 4,451
select
    (select count(*) from dbt_dev_staging.stg_ga4__purchases)
                                                                as transactions,
    (select sum(purchase_event_count - 1) from dbt_dev_staging.stg_ga4__purchases)
                                                                as duplicate_events,
    (select count(*) from dbt_dev_staging.stg_ga4__purchase_items)
                                                                as lines,
    (select count(distinct transaction_id) from dbt_dev_staging.stg_ga4__purchase_items)
                                                                as transactions_with_lines;

-- t3 · refunds against their order: what the refund rules will meet
select
    countif(refunded_amount > 0)                                as orders_with_refund,      -- 456
    countif(round(refunded_amount, 2) > round(gross_revenue, 2))
                                                                as refund_above_gross,      -- 0
    countif(round(refunded_amount, 2) > round(net_revenue, 2))
                                                                as refund_above_net_paid,   -- record
    countif(refunded_amount > 0 and is_cancelled)               as refund_after_cancellation,
    countif(refunded_amount > 0 and is_returned)                as refund_after_return,
    countif(refunded_amount > 0 and not is_cancelled and not is_returned)
                                                                as refund_without_either,   -- 5
    countif(refunded_amount > 0 and paid_at is null)            as refund_on_unpaid_order   -- 0
from dbt_dev_marts.fct_orders;

-- t3b · the orders behind refund_above_net_paid, if any: is it the order discount?
select
    order_id,
    gross_revenue,
    discount_amount,
    net_revenue,
    refunded_amount,
    current_status
from dbt_dev_marts.fct_orders
where round(refunded_amount, 2) > round(net_revenue, 2)
order by refunded_amount - net_revenue desc
limit 20;

-- t4 · illegal transitions: all of them, and those old enough to be settled
with

history as (

    select * from dbt_dev_intermediate.int_backend__order_status_history

),

high_water_mark as (

    select max(loaded_at) as loaded_through
    from history

)

select
    count(*)                                                    as status_rows,             -- 21,766
    countif(not history.is_legal_transition)                    as illegal_all,             -- 0
    any_value(high_water_mark.loaded_through)                   as loaded_through,
    countif(history.valid_from >= timestamp_sub(high_water_mark.loaded_through, interval 3 day))
                                                                as rows_not_yet_settled,
    countif(
        not history.is_legal_transition
        and history.valid_from < timestamp_sub(high_water_mark.loaded_through, interval 3 day)
    )                                                           as illegal_settled          -- 0
from history
cross join high_water_mark;

-- t5 · the contract's column list, read from the warehouse as paste-ready yml lines
select
    table_name,
    ordinal_position,
    concat('      - name: ', column_name, '\n        data_type: ', lower(data_type)) as yml_lines
from dbt_dev_marts.INFORMATION_SCHEMA.COLUMNS
where table_name in (
    'fct_orders', 'fct_order_items', 'dim_customers', 'dim_products',
    'fct_sessions', 'fct_returns', 'fct_nps',
    'agg_repeat_purchase_cohorts', 'agg_retention_cohorts'
)
order by table_name, ordinal_position;

-- t5b · how many columns each contract has to list
select
    table_name,
    count(*)                                                    as column_count
from dbt_dev_marts.INFORMATION_SCHEMA.COLUMNS
group by table_name
order by table_name;
