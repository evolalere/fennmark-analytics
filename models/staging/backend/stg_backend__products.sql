with source as (

    select * from {{ source('backend', 'products') }}

),

-- reference data, the one ref() allowed in staging: a human-maintained seed, not another model
overrides as (

    select * from {{ ref('product_category_overrides') }}

),

renamed as (

    select
        -- keys
        s.product_id,

        -- attributes
        s.product_name,
        -- sentinel for non-sized merch
        nullif(s.variant, 'Single Option Only')               as variant,
        -- as ga4 reported it: breadcrumbs and nav labels
        s.category                                            as raw_category,
        -- ledger: canonical category; per-sku row wins
        coalesce(by_sku.category, by_value.category, 'Other') as category,
        s.supplier,

        -- money (float64 in raw -> numeric)
        cast(s.list_price as numeric)                         as list_price,
        cast(s.cost_price as numeric)                         as cost_price,

        -- dates
        s.launch_date,
        s.loaded_at

    from source as s
    left join overrides as by_sku
        on s.product_id = by_sku.product_id
    left join overrides as by_value
        on by_value.product_id is null
            and s.category = by_value.raw_category

)

select * from renamed
