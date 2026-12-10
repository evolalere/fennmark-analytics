-- What does the view-to-purchase funnel look like by device, in the shape a chart reads?
-- One row per device category x funnel step (4 steps), from fct_sessions. Dashboard extract.
-- Counts only. A rate is sum(sessions_closed) / sum(viewed_sessions), or
-- / sum(previous_step_sessions), so it stays correct when devices are combined.

with

sessions as (

    select * from {{ ref('fct_sessions') }}

),

steps as (

    select
        1                                                      as step_number,
        'Viewed item'                                          as step_name
    union all
    select
        2                                                      as step_number,
        'Added to cart'                                        as step_name
    union all
    select
        3                                                      as step_number,
        'Began checkout'                                       as step_name
    union all
    select
        4                                                      as step_number,
        'Purchased'                                            as step_name

),

final as (

    select
        sessions.device_category,
        steps.step_number,
        steps.step_name,

        -- closed funnel: the step and every step before it, which is what the chart shows
        countif(sessions.funnel_depth >= steps.step_number)    as sessions_closed,

        -- open funnel: the step on its own, whatever came before it
        countif(
            case steps.step_number
                when 1 then sessions.has_view_item
                when 2 then sessions.has_add_to_cart
                when 3 then sessions.has_begin_checkout
                else sessions.has_purchase
            end
        )                                                      as sessions_open,

        -- denominators, repeated on every row so that sum / sum works at any level
        countif(sessions.funnel_depth >= steps.step_number - 1) as previous_step_sessions,
        countif(sessions.funnel_depth >= 1)                    as viewed_sessions,
        count(*)                                               as device_sessions

    from sessions
    cross join steps
    group by sessions.device_category, steps.step_number, steps.step_name

)

select * from final
