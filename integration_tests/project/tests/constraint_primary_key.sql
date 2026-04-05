{{
    config(
        meta={
            "dbt_data_test_hooks": {
                "post_hook_on_pass": "{{ dbt_data_test_hooks.create_primary_key(['order_id'], relation=ref('stg_orders'), rely=target.type == 'snowflake') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where order_id is null
