{{ config(limit=1) }}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
