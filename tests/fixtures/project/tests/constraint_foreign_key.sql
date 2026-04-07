-- depends_on: {{ ref('stg_customers') }}
-- depends_on: {{ ref('stg_orders') }}

{{
    config(
        meta={
            "test_post_hook_on_pass": [
                "{{ dbt_data_test_hooks.create_primary_key(['customer_id'], relation=ref('stg_customers'), rely=target.type == 'snowflake') }}",
                "{{ dbt_data_test_hooks.create_foreign_key(['customer_id'], pk_relation=ref('stg_customers'), pk_columns=['customer_id'], fk_relation=ref('stg_orders'), rely=target.type == 'snowflake') }}"
            ]
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where order_id < 0
