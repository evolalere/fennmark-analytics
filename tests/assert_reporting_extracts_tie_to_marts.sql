-- The dashboard extracts must add up to the marts they were built from.
-- Each check compares one total in an rpt_ model with the same total in its mart;
-- a row is returned for every check that disagrees.

with

checks as (

    select
        'funnel: sessions'                                     as check_name,
        (
            select sum(device_sessions) from {{ ref('rpt_funnel_by_device') }}
            where step_number = 1
        )                                                      as extract_total,
        (select count(*) from {{ ref('fct_sessions') }})       as mart_total

    union all

    select
        'orders: placed in the reporting period'               as check_name,
        (
            select sum(orders_placed) from {{ ref('rpt_orders_weekly_by_channel') }}
        )                                                      as extract_total,
        (
            select countif(is_in_reporting_period) from {{ ref('fct_orders') }}
        )                                                      as mart_total

    union all

    select
        'reconciliation: backend purchases'                    as check_name,
        (
            select sum(purchases) from {{ ref('rpt_reconciliation') }}
            where source_system = 'Backend'
        )                                                      as extract_total,
        (select count(*) from {{ ref('fct_orders') }})         as mart_total

)

select * from checks
where extract_total is distinct from mart_total
