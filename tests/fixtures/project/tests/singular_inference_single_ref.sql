{{
    config(
        meta={
            "test_post_hook": {
                "on_pass": "{{ data_test_hooks.primary_key(['order_id']) }}"
            }
        }
    )
}}

select *
from {{ ref('stg_singular_inference_target') }}
where order_id is null
