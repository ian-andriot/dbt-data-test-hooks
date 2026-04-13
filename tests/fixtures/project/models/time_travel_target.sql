{{ config(materialized='incremental', unique_key='id') }}

select 1 as id, 'good' as status

{% if is_incremental() and var('time_travel_bad_data', false) %}
union all
select 2 as id, 'bad' as status
{% endif %}
