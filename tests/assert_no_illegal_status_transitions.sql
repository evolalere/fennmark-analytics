-- Business rule (domain_spec section 4): an order only moves along the legal transitions.
-- Status events arrive up to 3 days late (docs/dbt_notes.md, week 9 r1). Until an earlier
-- event has landed, the event after it looks illegal. So the newest events are left out:
-- anything that happened within status_event_lateness_days of the newest load is not yet
-- settled and is not judged. Expected: no rows.

with

history as (

    select * from {{ ref('int_backend__order_status_history') }}

),

high_water_mark as (

    select max(loaded_at) as loaded_through
    from history

)

select
    history.event_id,
    history.order_id,
    history.previous_status,
    history.status,
    history.valid_from
from history
cross join high_water_mark
where not history.is_legal_transition
    and history.valid_from < timestamp_sub(
        high_water_mark.loaded_through,
        interval {{ var('status_event_lateness_days') }} day
    )
