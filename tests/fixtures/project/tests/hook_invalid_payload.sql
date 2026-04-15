{{ config(
    meta={
        "test_post_hook": {
            "on_pass": [
                {"transaction": false}
            ]
        }
    }
) }}

select *
from {{ ref('stg_orders') }}
where 1 = 0
