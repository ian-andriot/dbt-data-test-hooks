{{ config(store_failures_as="view") }}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
