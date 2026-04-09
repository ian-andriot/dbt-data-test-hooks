{{
    config(
        meta={
            "test_pre_hook": [
                "{{ integration_project.insert_audit_log_sql('singular_pre') }}",
                {"sql": "{{ integration_project.insert_audit_log_sql('singular_pre_outside') }}", "transaction": false}
            ],
            "test_post_hook": {
                "always": [
                    "{{ integration_project.insert_audit_log_sql('singular_always') }}",
                    {"sql": "{{ integration_project.insert_audit_log_sql('singular_always_outside') }}", "transaction": false}
                ],
                "on_pass": "{{ integration_project.insert_audit_log_sql('singular_pass') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where status = 'missing'
