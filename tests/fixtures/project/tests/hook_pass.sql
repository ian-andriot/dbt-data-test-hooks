{{
    config(
        meta={
            "dbt_data_test_hooks": {
                "pre_hook": [
                    "{{ integration_project.insert_audit_log_sql('singular_pre') }}",
                    {"sql": "{{ integration_project.insert_audit_log_sql('singular_pre_outside') }}", "transaction": false}
                ],
                "post_hook": "{{ integration_project.insert_audit_log_sql('singular_always') }}",
                "post_hook_on_pass": "{{ integration_project.insert_audit_log_sql('singular_pass') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where status = 'missing'
