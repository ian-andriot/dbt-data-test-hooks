{{
    config(
        meta={
            "test_post_hook": {
                "on_pass": "{{ data_test_hooks.primary_key(['order_id'], relation=ref('stg_orders'), rely=target.type == 'snowflake') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where order_id is null
