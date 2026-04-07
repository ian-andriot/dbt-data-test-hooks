{{
    config(
        meta={
            "test_post_hook": "{{ integration_project.insert_audit_log_sql('singular_fail_always') }}",
            "test_post_hook_on_fail": "{{ integration_project.insert_audit_log_sql('singular_fail') }}"
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
