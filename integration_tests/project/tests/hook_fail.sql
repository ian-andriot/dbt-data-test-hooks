{{
    config(
        meta={
            "dbt_data_test_hooks": {
                "post_hook": "{{ integration_project.insert_audit_log_sql('singular_fail_always') }}",
                "post_hook_on_fail": "{{ integration_project.insert_audit_log_sql('singular_fail') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
