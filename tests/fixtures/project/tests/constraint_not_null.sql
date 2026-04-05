{{
    config(
        meta={
            "dbt_data_test_hooks": {
                "post_hook_on_pass": "{{ dbt_data_test_hooks.create_not_null(['status'], relation=ref('stg_orders')) }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where order_id < 0
