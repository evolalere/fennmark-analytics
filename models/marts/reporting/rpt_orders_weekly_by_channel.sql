-- What were orders, revenue, cancellations and return requests per week by channel?
-- One row per order week x channel, orders placed in the reporting period. Dashboard extract.
-- Counts and amounts only: cancellation rate = orders_cancelled / orders_placed,
-- return rate = orders_with_return_request / orders_delivered, both as sum / sum.

with

orders as (

    select * from {{ ref('fct_orders') }}
    where is_in_reporting_period

),

return_lines as (

    select * from {{ ref('fct_returns') }}
    where return_line_number = 1

),

-- one row per order that has at least one return request
return_requests as (

    select
        order_id,
        count(*)                                               as return_request_count
    from return_lines
    group by order_id

),

final as (

    select
        orders.order_week,
        orders.channel,

        -- counts
        count(*)                                               as orders_placed,
        countif(orders.is_cancelled)                           as orders_cancelled,
        countif(orders.is_delivered)                           as orders_delivered,
        countif(return_requests.order_id is not null)          as orders_with_return_request,
        countif(orders.reconciliation_category = 'backend_only') as orders_ga4_missed,

        -- amounts in usd: the orders recorded in another currency are left out (week 8, m3)
        cast(sum(
            case
                when orders.is_cancelled or orders.has_currency_mismatch then 0
                else orders.net_revenue
            end
        ) as numeric)                                          as net_revenue_usd,
        cast(sum(
            case
                when orders.has_currency_mismatch then 0
                else orders.refunded_amount
            end
        ) as numeric)                                          as refunded_usd

    from orders
    left join return_requests
        on orders.order_id = return_requests.order_id
    group by orders.order_week, orders.channel

)

select * from final
