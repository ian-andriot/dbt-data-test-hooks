{{
    config(
        meta={
            "dbt_data_test_hooks": {
                "pre_hook": "{{ dbt_data_test_hooks.wait_for_tests_completion(['wait_target'], max_attempts=1, poll_interval=0) }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where status = 'missing'
