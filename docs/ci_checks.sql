
-- c1 · what does CI cost? Bytes processed by the service account, per day.
select
    date(creation_time)                                         as run_date,
    count(*)                                                    as jobs,
    round(sum(total_bytes_processed) / pow(1024, 3), 2)         as gib_processed
from `region-us`.INFORMATION_SCHEMA.JOBS_BY_PROJECT
where user_email = 'dbt-ci@fennmark-analytics.iam.gserviceaccount.com'
    and parent_job_id is null
    and creation_time >= timestamp_sub(current_timestamp(), interval 7 day)
group by run_date
order by run_date desc;

-- c2 · which datasets did CI create, and when?
select
    schema_name,
    creation_time
from `region-us`.INFORMATION_SCHEMA.SCHEMATA
where schema_name like 'dbt_ci%'
    or schema_name like 'dbt_prod%'
order by schema_name;

-- c3 · does the CI build equal the dev build? Same counts in both marts datasets.
select
    'dev'                                                       as build,
    count(*)                                                    as orders,
    countif(is_cancelled)                                       as cancelled_orders,
    countif(refunded_amount > 0)                                as orders_with_refund
from dbt_dev_marts.fct_orders
union all
select
    'ci'                                                        as build,
    count(*)                                                    as orders,
    countif(is_cancelled)                                       as cancelled_orders,
    countif(refunded_amount > 0)                                as orders_with_refund
from dbt_ci_marts.fct_orders;
