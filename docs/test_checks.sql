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

