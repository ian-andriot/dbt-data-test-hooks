{{
    config(
        store_failures_as="table",
        meta={
            "test_post_hook": {
                "always": "{{ integration_project.insert_audit_log_sql('store_failures_always') }}"
            }
        }
    )
}}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
