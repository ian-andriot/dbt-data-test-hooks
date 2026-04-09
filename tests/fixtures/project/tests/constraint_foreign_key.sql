-- depends_on: {{ ref('stg_customers') }}
-- depends_on: {{ ref('stg_orders') }}

{{
    config(
        meta={
            "test_post_hook": {
                "on_pass": [
                    "{{ data_test_hooks.primary_key(['customer_id'], relation=ref('stg_customers'), rely=target.type == 'snowflake') }}",
                    "{{ data_test_hooks.foreign_key(['customer_id'], pk_relation=ref('stg_customers'), pk_columns=['customer_id'], fk_relation=ref('stg_orders'), rely=target.type == 'snowflake') }}"
                ]
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where order_id < 0
