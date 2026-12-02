select
    customer_id,
    customer_name,
    country
from (
    select
        customer_id,
        initcap(customer_name) as customer_name,
        country,
        row_number() over (partition by customer_id order by customer_name) as rn
    from {{ source('raw_retail', 'customers') }}
    where customer_id is not null
)
where rn = 1