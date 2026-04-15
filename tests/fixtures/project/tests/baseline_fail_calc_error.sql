{{ config(fail_calc="sum(amount)", error_if="> 500", warn_if="> 0") }}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
