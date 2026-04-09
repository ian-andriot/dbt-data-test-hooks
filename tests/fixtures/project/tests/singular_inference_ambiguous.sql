{{
    config(
        meta={
            "test_post_hook": {
                "on_pass": "{{ data_test_hooks.create_not_null() }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where order_id < 0
