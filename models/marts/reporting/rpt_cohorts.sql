-- Of a weekly cohort, how many ordered again or came back n weeks later?
-- One row per cohort type x cohort week x weeks since first, for both cohort models.
-- Dashboard extract. Two things the agg_ models leave to the reader are done here once:
-- only cells whose whole week lies inside the reporting period are kept, and a cell in which
-- nobody was active is a row with 0 instead of a missing row.

with

repeat_purchase as (

    select * from {{ ref('agg_repeat_purchase_cohorts') }}

),

retention as (

    select * from {{ ref('agg_retention_cohorts') }}

),

unioned as (

    select
        'repeat_purchase'                                      as cohort_type,
        cohort_week,
        weeks_since_first_order                                as weeks_since_first,
        cohort_size,
        active_customers                                       as active_count
    from repeat_purchase

    union all

    select
        'visitor_retention'                                    as cohort_type,
        cohort_week,
        weeks_since_first_session                              as weeks_since_first,
        cohort_size,
        active_visitors                                        as active_count
    from retention

),

-- week 0 exists for every cohort and carries its size
cohorts as (

    select
        cohort_type,
        cohort_week,
        cohort_size
    from unioned
    where weeks_since_first = 0
        and cohort_week >= date '{{ var("reporting_start_date") }}'

),

-- every cell that can be compared: its 7 days end on or before the reporting end date
grid as (

    select
        cohorts.cohort_type,
        cohorts.cohort_week,
        cohorts.cohort_size,
        weeks_since_first
    from cohorts
    cross join unnest(generate_array(0, 52)) as weeks_since_first
    where
        date_add(cohorts.cohort_week, interval (weeks_since_first + 1) * 7 - 1 day)
        <= date '{{ var("reporting_end_date") }}'

),

final as (

    select
        grid.cohort_type,
        grid.cohort_week,
        grid.weeks_since_first,
        grid.cohort_size,
        coalesce(unioned.active_count, 0)                      as active_count
    from grid
    left join unioned
        on
            grid.cohort_type = unioned.cohort_type
            and grid.cohort_week = unioned.cohort_week
            and grid.weeks_since_first = unioned.weeks_since_first

)

select * from final
