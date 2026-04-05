{{ config(store_failures_as="table") }}

select *
from {{ ref('stg_orders') }}
where status = 'returned'

