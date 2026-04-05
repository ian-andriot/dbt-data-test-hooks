{{
    config(
        meta={
            "dbt_data_test_hooks": {
                "post_hook_on_pass": "{{ dbt_data_test_hooks.create_foreign_key(['customer_id'], pk_relation=ref('stg_customers'), pk_columns=['customer_id'], fk_relation=ref('stg_orders'), rely=target.type == 'snowflake') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where order_id < 0
