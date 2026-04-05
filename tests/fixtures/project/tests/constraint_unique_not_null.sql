{{
    config(
        meta={
            "dbt_data_test_hooks": {
                "post_hook_on_pass": [
                    "{{ dbt_data_test_hooks.create_unique(['email'], relation=ref('stg_customers'), rely=target.type == 'snowflake') }}"
                ]
            }
        }
    )
}}

select *
from {{ ref('stg_customers') }}
where customer_id < 0
