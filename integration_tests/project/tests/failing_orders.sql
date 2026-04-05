select *
from {{ ref('orders') }}
where status = 'returned'

