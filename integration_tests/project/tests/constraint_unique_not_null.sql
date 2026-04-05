{{
    config(
        post_hook_on_pass=[
            "{{ dbt_data_test_hooks.create_unique(['email'], relation=ref('stg_customers')) }}"
        ]
    )
}}

select *
from {{ ref('stg_customers') }}
where customer_id < 0
