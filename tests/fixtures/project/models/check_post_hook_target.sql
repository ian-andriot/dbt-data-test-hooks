{{
    config(
        post_hook="{{ data_test_hooks.create_check(expression=\"status in ('placed', 'returned')\", relation=this) if target.type in ['duckdb', 'snowflake'] else '' }}"
    )
}}

select 1 as id, 'placed' as status
