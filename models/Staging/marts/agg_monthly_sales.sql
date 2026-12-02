select
    date_trunc('month', order_date) as sales_month,
    sum(quantity) as total_quantity_sold,
    sum(total_revenue) as total_monthly_revenue
from {{ ref('fact_sales') }}
group by 1
order by sales_month