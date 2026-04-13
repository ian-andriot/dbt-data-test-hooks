{% macro primary_key(columns=none, relation=none, constraint_name=none, rely=none) %}
    {{ return(adapter.dispatch('create_primary_key', 'data_test_hooks')(columns, relation, constraint_name, rely)) }}
{% endmacro %}


{% macro create_unique(columns=none, relation=none, constraint_name=none, rely=none) %}
    {{ return(adapter.dispatch('create_unique', 'data_test_hooks')(columns, relation, constraint_name, rely)) }}
{% endmacro %}


{% macro create_not_null(columns=none, relation=none) %}
    {{ return(adapter.dispatch('create_not_null', 'data_test_hooks')(columns, relation)) }}
{% endmacro %}


{% macro foreign_key(columns=none, pk_relation=none, pk_columns=none, fk_relation=none, constraint_name=none, rely=none) %}
    {{ return(adapter.dispatch('create_foreign_key', 'data_test_hooks')(columns, pk_relation, pk_columns, fk_relation, constraint_name, rely)) }}
{% endmacro %}


{% macro backup_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {{ return(adapter.dispatch('backup_relation', 'data_test_hooks')(relation, backup_relation, backup_suffix, transient)) }}
{% endmacro %}


{% macro restore_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {{ return(adapter.dispatch('restore_relation', 'data_test_hooks')(relation, backup_relation, backup_suffix, transient)) }}
{% endmacro %}


{% macro drop_backup_relation(relation=none, backup_relation=none, backup_suffix=none) %}
    {{ return(adapter.dispatch('drop_backup_relation', 'data_test_hooks')(relation, backup_relation, backup_suffix)) }}
{% endmacro %}


{% macro restore_relation_from_time_travel(relation=none, timestamp=none, ignore_missing_relation=false) %}
    {{ return(adapter.dispatch('restore_relation_from_time_travel', 'data_test_hooks')(relation, timestamp, ignore_missing_relation)) }}
{% endmacro %}


{% macro resolve_backup_target_relation(relation) %}
    {% if relation is not none %}
        {{ return(relation) }}
    {% endif %}

    {% if this is defined and this %}
        {{ return(this) }}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve a target relation for backup/restore. Pass `relation=` explicitly or call the helper from model context where `this` is available.") }}
{% endmacro %}


{% macro resolve_graph_target_relation(relation=none, target_name='target relation') %}
    {% if relation is not none %}
        {{ return(relation) }}
    {% endif %}

    {% set attached_node = none %}
    {% if model.get('attached_node') %}
        {% if graph.nodes.get(model['attached_node']) %}
            {% set attached_node = graph.nodes[model['attached_node']] %}
        {% elif graph.sources.get(model['attached_node']) %}
            {% set attached_node = graph.sources[model['attached_node']] %}
        {% endif %}
    {% endif %}

    {% if attached_node is none and model.get('depends_on') and model['depends_on'].get('nodes') %}
        {% for dependency in model['depends_on']['nodes'] %}
            {% if attached_node is none %}
                {% if graph.nodes.get(dependency) %}
                    {% set candidate = graph.nodes[dependency] %}
                    {% if candidate.resource_type != 'test' %}
                        {% set attached_node = candidate %}
                    {% endif %}
                {% elif graph.sources.get(dependency) %}
                    {% set attached_node = graph.sources[dependency] %}
                {% endif %}
            {% endif %}
        {% endfor %}
    {% endif %}

    {% if attached_node is none and model.get('sources') and (model['sources'] | length) > 0 %}
        {% set source_reference = model['sources'][0] %}
        {{ return(source(source_reference[0], source_reference[1])) }}
    {% endif %}

    {% if attached_node %}
        {{ return(api.Relation.create(
            database=attached_node.database,
            schema=attached_node.schema,
            identifier=attached_node.alias or attached_node.identifier or attached_node.name
        )) }}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve a " ~ target_name ~ ". Pass `relation=` explicitly.") }}
{% endmacro %}


{% macro resolve_constraint_columns(columns=none, macro_name='constraint helper') %}
    {% if columns is string %}
        {{ return([columns]) }}
    {% endif %}

    {% if columns is not none %}
        {{ return(columns) }}
    {% endif %}

    {% if column_name is defined and column_name %}
        {{ return([column_name]) }}
    {% endif %}

    {% if model.get('column_name') %}
        {{ return([model['column_name']]) }}
    {% endif %}

    {% if model.get('test_metadata') and model['test_metadata'].get('kwargs') and model['test_metadata']['kwargs'].get('column_name') %}
        {{ return([model['test_metadata']['kwargs']['column_name']]) }}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve columns for " ~ macro_name ~ ". Pass `columns=` explicitly.") }}
{% endmacro %}


{% macro resolve_backup_relation(target_relation, backup_relation=none, backup_suffix=none) %}
    {% if backup_relation is not none %}
        {{ return(backup_relation) }}
    {% endif %}

    {% set backup_relation_type = target_relation.type or 'table' %}
    {% if backup_suffix is not none %}
        {{ return(make_backup_relation(target_relation, backup_relation_type, backup_suffix)) }}
    {% endif %}
    {{ return(make_backup_relation(target_relation, backup_relation_type)) }}
{% endmacro %}


{% macro default__create_primary_key(columns, relation=none, constraint_name=none, rely=none) %}
    {{ exceptions.raise_compiler_error("create_primary_key is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__create_unique(columns, relation=none, constraint_name=none, rely=none) %}
    {{ exceptions.raise_compiler_error("create_unique is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__create_not_null(columns, relation=none) %}
    {{ exceptions.raise_compiler_error("create_not_null is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__create_foreign_key(columns, pk_relation, pk_columns, fk_relation=none, constraint_name=none, rely=none) %}
    {{ exceptions.raise_compiler_error("create_foreign_key is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__backup_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {{ exceptions.raise_compiler_error("backup_relation is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__restore_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {{ exceptions.raise_compiler_error("restore_relation is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__drop_backup_relation(relation=none, backup_relation=none, backup_suffix=none) %}
    {{ exceptions.raise_compiler_error("drop_backup_relation is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__restore_relation_from_time_travel(relation=none, timestamp=none, ignore_missing_relation=false) %}
    {{ exceptions.raise_compiler_error("restore_relation_from_time_travel is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro duckdb__create_primary_key(columns, relation=none, constraint_name=none, rely=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_primary_key') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_primary_key') %}
    {% set column_csv = resolved_columns | join(', ') %}
    {% do run_query("alter table " ~ target_relation ~ " add primary key (" ~ column_csv ~ ")") %}
    {{ return('') }}
{% endmacro %}


{% macro duckdb__create_unique(columns, relation=none, constraint_name=none, rely=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_unique') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_unique') %}
    {% set index_name = constraint_name or (target_relation.identifier ~ "_" ~ (resolved_columns | join('_')) ~ "_uk") %}
    {% set column_csv = resolved_columns | join(', ') %}
    {% do run_query("create unique index if not exists " ~ index_name ~ " on " ~ target_relation ~ " (" ~ column_csv ~ ")") %}
    {{ return('') }}
{% endmacro %}


{% macro duckdb__create_not_null(columns, relation=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_not_null') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_not_null') %}
    {% for column in resolved_columns %}
        {% do run_query("alter table " ~ target_relation ~ " alter column " ~ column ~ " set not null") %}
    {% endfor %}
    {{ return('') }}
{% endmacro %}


{% macro duckdb__create_foreign_key(columns, pk_relation, pk_columns, fk_relation=none, constraint_name=none, rely=none) %}
    {% do data_test_hooks.resolve_graph_target_relation(fk_relation, 'target relation for create_foreign_key') %}
    {% do data_test_hooks.resolve_constraint_columns(columns, 'create_foreign_key') %}
    {% if pk_relation is none %}
        {{ exceptions.raise_compiler_error("create_foreign_key requires `pk_relation=`.") }}
    {% endif %}
    {% if pk_columns is none %}
        {{ exceptions.raise_compiler_error("create_foreign_key requires `pk_columns=`.") }}
    {% endif %}
    {% do log("DuckDB does not support adding foreign keys via alter table; skipping create_foreign_key", info=true) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_primary_key(columns, relation=none, constraint_name=none, rely=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_primary_key') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_primary_key') %}
    {% set resolved_name = constraint_name or (target_relation.identifier ~ "_" ~ (resolved_columns | join('_')) ~ "_PK") | upper %}
    {% set column_csv = resolved_columns | join(', ') %}
    {% set rely_sql = " rely" if rely else "" %}
    {% do run_query("alter table " ~ target_relation ~ " add constraint " ~ resolved_name ~ " primary key (" ~ column_csv ~ ")" ~ rely_sql) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_unique(columns, relation=none, constraint_name=none, rely=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_unique') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_unique') %}
    {% set resolved_name = constraint_name or (target_relation.identifier ~ "_" ~ (resolved_columns | join('_')) ~ "_UK") | upper %}
    {% set column_csv = resolved_columns | join(', ') %}
    {% set rely_sql = " rely" if rely else "" %}
    {% do run_query("alter table " ~ target_relation ~ " add constraint " ~ resolved_name ~ " unique (" ~ column_csv ~ ")" ~ rely_sql) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_not_null(columns, relation=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_not_null') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_not_null') %}
    {% for column in resolved_columns %}
        {% do run_query("alter table " ~ target_relation ~ " modify column " ~ column ~ " set not null") %}
    {% endfor %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_foreign_key(columns, pk_relation, pk_columns, fk_relation=none, constraint_name=none, rely=none) %}
    {% set child_relation = data_test_hooks.resolve_graph_target_relation(fk_relation, 'target relation for create_foreign_key') %}
    {% set child_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_foreign_key') %}
    {% if pk_relation is none %}
        {{ exceptions.raise_compiler_error("create_foreign_key requires `pk_relation=`.") }}
    {% endif %}
    {% if pk_columns is string %}
        {% set resolved_pk_columns = [pk_columns] %}
    {% elif pk_columns is not none %}
        {% set resolved_pk_columns = pk_columns %}
    {% else %}
        {{ exceptions.raise_compiler_error("create_foreign_key requires `pk_columns=`.") }}
    {% endif %}
    {% set resolved_name = constraint_name or (child_relation.identifier ~ "_" ~ (child_columns | join('_')) ~ "_FK") | upper %}
    {% set fk_csv = child_columns | join(', ') %}
    {% set pk_csv = resolved_pk_columns | join(', ') %}
    {% set rely_sql = " rely" if rely else "" %}
    {% do run_query("alter table " ~ child_relation ~ " add constraint " ~ resolved_name ~ " foreign key (" ~ fk_csv ~ ") references " ~ pk_relation ~ " (" ~ pk_csv ~ ")" ~ rely_sql) %}
    {{ return('') }}
{% endmacro %}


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
