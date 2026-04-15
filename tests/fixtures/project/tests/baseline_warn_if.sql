{{ config(error_if="> 10", warn_if="> 0") }}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
