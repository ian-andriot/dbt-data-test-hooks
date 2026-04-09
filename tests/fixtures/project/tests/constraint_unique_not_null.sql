{{
    config(
        meta={
            "test_post_hook": {
                "on_pass": [
                    "{{ data_test_hooks.create_unique(['email'], relation=ref('stg_customers'), rely=target.type == 'snowflake') }}"
                ]
            }
        }
    )
}}

select *
from {{ ref('stg_customers') }}
where customer_id < 0
