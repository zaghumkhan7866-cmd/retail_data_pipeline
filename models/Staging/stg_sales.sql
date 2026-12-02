select
    order_id,
    customer_id,
    product_id,
    cast(quantity as int) as quantity,
    cast(order_date as date) as order_date
from {{ source('raw_retail', 'sales') }}
where order_id is not null 
  and customer_id is not null 
  and product_id is not null 
  and quantity > 0