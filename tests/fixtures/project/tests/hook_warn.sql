{{
    config(
        error_if="> 10",
        warn_if="> 0",
        meta={
            "test_post_hook": {
                "always": "{{ integration_project.insert_audit_log_sql('singular_warn_always') }}",
                "on_pass": "{{ integration_project.insert_audit_log_sql('singular_warn_pass') }}",
                "on_fail": "{{ integration_project.insert_audit_log_sql('singular_warn_fail') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
