{{ config(
    enabled=var('enable_backup_default_target', false),
    materialized='table',
    pre_hook="{{ integration_project.backup_this_relation_if_exists() }}"
) }}

select * from {{ ref('orders') }}
