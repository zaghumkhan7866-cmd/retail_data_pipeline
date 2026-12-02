{{
    config(
        materialized='incremental',
        unique_key=['order_id', 'product_id']
    )
}}

with sales_filtered as (
    select * from {{ ref('stg_sales') }}
    {% if is_incremental() %}
        where order_date >= (select max(order_date) from {{ this }})
    {% endif %}
),

deduped_sales as (
    select
        order_id,
        customer_id,
        product_id,
        sum(quantity) as quantity,
        max(order_date) as order_date
    from sales_filtered
    group by 1, 2, 3
),

products as (
    select * from {{ ref('dim_product') }}
)

select
    s.order_id,
    s.customer_id,
    s.product_id,
    s.quantity,
    s.order_date,
    p.unit_price,
    (s.quantity * p.unit_price) as total_revenue
from deduped_sales s
left join products p
    on s.product_id = p.product_id