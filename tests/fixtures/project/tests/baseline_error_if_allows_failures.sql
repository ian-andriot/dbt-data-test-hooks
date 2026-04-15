{{ config(error_if="> 10", warn_if="> 10") }}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
