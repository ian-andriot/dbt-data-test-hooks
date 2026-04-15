{{
    config(
        meta={
            "test_post_hook": {
                "on_pass": "{{ data_test_hooks.primary_key(['order_id', 'customer_id'], relation=ref('stg_multi_column_pk_target'), rely=target.type == 'snowflake') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_multi_column_pk_target') }}
where order_id is null
   or customer_id is null
