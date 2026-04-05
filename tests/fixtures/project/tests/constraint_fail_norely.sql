{{
    config(
        meta={
            "dbt_data_test_hooks": {
                "post_hook_on_fail": "{{ dbt_data_test_hooks.create_unique(['customer_id'], relation=ref('stg_customers'), constraint_name='stg_customers_customer_id_fail_uk') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_customers') }}
where customer_id = 10
