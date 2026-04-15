{{
    config(
        meta={
            "test_post_hook": {
                "on_pass": "{{ data_test_hooks.primary_key(['order_id']) }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }} orders
left join {{ ref('stg_customers') }} customers
  on orders.customer_id = customers.customer_id
where customers.customer_id is null
