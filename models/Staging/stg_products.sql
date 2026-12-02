select
    product_id,
    product_name,
    category,
    cast(unit_price as float) as unit_price
from {{ source('raw_retail', 'products') }}
where product_id is not null