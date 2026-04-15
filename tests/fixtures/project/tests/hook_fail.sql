{{
    config(
        meta={
            "test_post_hook": {
                "always": "{{ integration_project.insert_audit_log_sql('singular_fail_always') }}",
                "on_fail": [
                    "{{ integration_project.insert_audit_log_sql('singular_fail') }}",
                    {"sql": "{{ integration_project.insert_audit_log_sql('singular_fail_outside') }}", "transaction": false}
                ]
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
