{{
    config(
        severity='error',
        warn_if='> 0',
        error_if='> 5',
        store_failures=true
    )
}}

-- Business rule: money goes back only for an order that was paid and then cancelled, or
-- delivered and then returned. Returns every refunded order that is neither.
-- 5 rows are known and deliberate (refund on an order still 'shipped', no return, no status
-- event: generator README, problem ledger). They WARN on every build so they stay visible;
-- a sixth is an ERROR. The rows are stored in the dbt_test__audit dataset for inspection.

select
    order_id,
    current_status,
    paid_at,
    cancelled_at,
    returned_at,
    refunded_amount
from {{ ref('fct_orders') }}
where refunded_amount > 0
    and not (
        paid_at is not null
        and (is_cancelled or is_returned)
    )
