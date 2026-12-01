-- Business rule (domain_spec section 4): refund value <= order value, always.
-- Order value is gross_revenue, the amount the generator guarantees a refund stays within.
-- Refunds are summed per order in fct_orders and compared in the order's own currency.
-- Returns the orders that break the rule. Expected: no rows.

select
    order_id,
    currency,
    gross_revenue,
    net_revenue,
    refunded_amount,
    refunded_amount - gross_revenue                            as refunded_above_order_value
from {{ ref('fct_orders') }}
where round(refunded_amount, 2) > round(gross_revenue, 2)
