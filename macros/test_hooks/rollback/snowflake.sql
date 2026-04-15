{% macro snowflake__backup_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {% set target_relation = data_test_hooks.resolve_backup_target_relation(relation) %}
    {% set backup_target_relation = data_test_hooks.resolve_backup_relation(target_relation, backup_relation, backup_suffix) %}
    {% do data_test_hooks.snowflake_validate_backup_relation_type(target_relation) %}
    {% set relation_kind = data_test_hooks.snowflake_table_kind_sql(target_relation, transient) %}
    {% do data_test_hooks.snowflake_clone_backup_relation(target_relation, backup_target_relation, relation_kind) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__restore_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {% set target_relation = data_test_hooks.resolve_backup_target_relation(relation) %}
    {% set backup_target_relation = data_test_hooks.resolve_backup_relation(target_relation, backup_relation, backup_suffix) %}
    {% do data_test_hooks.snowflake_validate_backup_relation_type(target_relation) %}
    {% set relation_kind = data_test_hooks.snowflake_table_kind_sql(target_relation, transient) %}
    {% do data_test_hooks.snowflake_restore_from_backup_relation(target_relation, backup_target_relation, relation_kind) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__drop_backup_relation(relation=none, backup_relation=none, backup_suffix=none) %}
    {% set target_relation = data_test_hooks.resolve_backup_target_relation(relation) %}
    {% set backup_target_relation = data_test_hooks.resolve_backup_relation(target_relation, backup_relation, backup_suffix) %}
    {% do data_test_hooks.snowflake_drop_backup_table(backup_target_relation) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__restore_relation_from_time_travel(relation=none, timestamp=none, ignore_missing_relation=false) %}
    {% set target_relation = data_test_hooks.resolve_backup_target_relation(relation) %}
    {% do data_test_hooks.snowflake_validate_time_travel_relation_type(target_relation) %}
    {% set timestamp_sql = data_test_hooks.snowflake_time_travel_timestamp_sql(timestamp) %}
    {% do run_query(data_test_hooks.snowflake_time_travel_restore_sql(target_relation, timestamp_sql, ignore_missing_relation)) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake_validate_backup_relation_type(relation) %}
    {% set relation_type = data_test_hooks.snowflake_backup_relation_type(relation) %}
    {% if relation_type != 'table' %}
        {{ exceptions.raise_compiler_error("backup_relation and restore_relation currently support Snowflake tables only. Got relation type `" ~ relation_type ~ "` for " ~ relation ~ ".") }}
    {% endif %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake_validate_time_travel_relation_type(relation) %}
    {% set relation_type = data_test_hooks.snowflake_backup_relation_type(relation) %}
    {% if relation_type not in ['table', 'unknown'] %}
        {{ exceptions.raise_compiler_error("restore_relation_from_time_travel currently supports Snowflake tables only. Got relation type `" ~ relation_type ~ "` for " ~ relation ~ ".") }}
    {% endif %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake_time_travel_timestamp_sql(timestamp=none) %}
    {% set resolved_timestamp = timestamp or run_started_at %}
    {% set timestamp_string = resolved_timestamp if resolved_timestamp is string else resolved_timestamp.isoformat() %}
    {% set escaped_timestamp = timestamp_string | replace("'", "''") %}
    {{ return("to_timestamp_tz('" ~ escaped_timestamp ~ "')") }}
{% endmacro %}


{% macro snowflake_time_travel_restore_sql(relation, timestamp_sql, ignore_missing_relation=false) %}
    {% set restore_sql %}
execute immediate $$
begin
    insert overwrite into {{ relation }}
    select *
    from {{ relation }} before (timestamp => {{ timestamp_sql }});
exception
    when statement_error then
        {% if ignore_missing_relation %}
        let sqlcode_text varchar := sqlcode::varchar;
        if (sqlcode_text = '2003' or sqlerrm ilike '%does not exist%' or sqlerrm ilike '%does not exist or not authorized%') then
            return 'restore_relation_from_time_travel skipped missing relation';
        end if;
        {% endif %}
        raise;
end;
$$
    {% endset %}
    {{ return(restore_sql) }}
{% endmacro %}


{% macro snowflake_clone_backup_relation(target_relation, backup_relation, relation_kind) %}
    {% do run_query("create or replace " ~ relation_kind ~ " " ~ backup_relation ~ " clone " ~ target_relation) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake_restore_from_backup_relation(target_relation, backup_relation, relation_kind) %}
    {% if adapter.get_relation(database=target_relation.database, schema=target_relation.schema, identifier=target_relation.identifier) is not none %}
        {% do run_query("alter table " ~ target_relation ~ " swap with " ~ backup_relation) %}
    {% else %}
        {% do run_query("create or replace " ~ relation_kind ~ " " ~ target_relation ~ " clone " ~ backup_relation) %}
    {% endif %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake_drop_backup_table(backup_relation) %}
    {% do run_query("drop table if exists " ~ backup_relation) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake_table_kind_sql(relation, transient=none) %}
    {% set relation_config = transient %}
    {% if relation_config is none %}
        {% set relation_config = data_test_hooks.snowflake_relation_transient_config(relation) %}
    {% endif %}
    {% if relation_config is not none %}
        {% if relation_config %}
            {{ return('transient table') }}
        {% endif %}
        {{ return('table') }}
    {% endif %}
    {{ exceptions.raise_compiler_error("Could not determine whether " ~ relation ~ " should be backed up as a transient or permanent table. Pass `transient=` explicitly when dbt node config is not available.") }}
{% endmacro %}


{% macro snowflake_relation_transient_config(relation) %}
    {% if data_test_hooks.relation_matches_current_this(relation) %}
        {{ return(config.get('transient')) }}
    {% endif %}

    {{ return(none) }}
{% endmacro %}


{% macro snowflake_backup_relation_type(relation) %}
    {% if relation.type %}
        {{ return(relation.type) }}
    {% endif %}

    {% if data_test_hooks.relation_matches_current_this(relation) %}
        {% set materialized = config.get('materialized') %}
        {% if materialized == 'incremental' %}
            {{ return('table') }}
        {% endif %}
        {{ return(materialized) }}
    {% endif %}

    {{ return('unknown') }}
{% endmacro %}


{% macro relation_matches_current_this(relation) %}
    {% if this is not defined or not this %}
        {{ return(false) }}
    {% endif %}

    {{ return(
        ((relation.database or '') | upper) == ((this.database or '') | upper)
        and ((relation.schema or '') | upper) == ((this.schema or '') | upper)
        and ((relation.identifier or '') | upper) == ((this.identifier or '') | upper)
    ) }}
{% endmacro %}
