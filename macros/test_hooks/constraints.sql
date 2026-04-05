{% macro create_primary_key(columns=none, relation=none, constraint_name=none, rely=none) %}
    {{ return(adapter.dispatch('create_primary_key', 'dbt_data_test_hooks')(columns, relation, constraint_name, rely)) }}
{% endmacro %}


{% macro create_unique(columns=none, relation=none, constraint_name=none, rely=none) %}
    {{ return(adapter.dispatch('create_unique', 'dbt_data_test_hooks')(columns, relation, constraint_name, rely)) }}
{% endmacro %}


{% macro create_not_null(columns=none, relation=none) %}
    {{ return(adapter.dispatch('create_not_null', 'dbt_data_test_hooks')(columns, relation)) }}
{% endmacro %}


{% macro create_foreign_key(columns=none, pk_relation=none, pk_columns=none, fk_relation=none, constraint_name=none, rely=none) %}
    {{ return(adapter.dispatch('create_foreign_key', 'dbt_data_test_hooks')(columns, pk_relation, pk_columns, fk_relation, constraint_name, rely)) }}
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


{% macro duckdb__create_primary_key(columns, relation=none, constraint_name=none, rely=none) %}
    {% if relation is not none %}
        {% set target_relation = relation %}
    {% elif model.get('attached_node') and graph.nodes.get(model['attached_node']) %}
        {% set attached_node = graph.nodes[model['attached_node']] %}
        {% set target_relation = api.Relation.create(database=attached_node.database, schema=attached_node.schema, identifier=attached_node.alias) %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve a target relation for create_primary_key. Pass `relation=` explicitly.") }}
    {% endif %}
    {% if columns is string %}
        {% set resolved_columns = [columns] %}
    {% elif columns is not none %}
        {% set resolved_columns = columns %}
    {% elif column_name is defined and column_name %}
        {% set resolved_columns = [column_name] %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve columns for create_primary_key. Pass `columns=` explicitly.") }}
    {% endif %}
    {% set column_csv = resolved_columns | join(', ') %}
    {% do run_query("alter table " ~ target_relation ~ " add primary key (" ~ column_csv ~ ")") %}
    {{ return('') }}
{% endmacro %}


{% macro duckdb__create_unique(columns, relation=none, constraint_name=none, rely=none) %}
    {% if relation is not none %}
        {% set target_relation = relation %}
    {% elif model.get('attached_node') and graph.nodes.get(model['attached_node']) %}
        {% set attached_node = graph.nodes[model['attached_node']] %}
        {% set target_relation = api.Relation.create(database=attached_node.database, schema=attached_node.schema, identifier=attached_node.alias) %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve a target relation for create_unique. Pass `relation=` explicitly.") }}
    {% endif %}
    {% if columns is string %}
        {% set resolved_columns = [columns] %}
    {% elif columns is not none %}
        {% set resolved_columns = columns %}
    {% elif column_name is defined and column_name %}
        {% set resolved_columns = [column_name] %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve columns for create_unique. Pass `columns=` explicitly.") }}
    {% endif %}
    {% set index_name = constraint_name or (target_relation.identifier ~ "_" ~ (resolved_columns | join('_')) ~ "_uk") %}
    {% set column_csv = resolved_columns | join(', ') %}
    {% do run_query("create unique index if not exists " ~ index_name ~ " on " ~ target_relation ~ " (" ~ column_csv ~ ")") %}
    {{ return('') }}
{% endmacro %}


{% macro duckdb__create_not_null(columns, relation=none) %}
    {% if relation is not none %}
        {% set target_relation = relation %}
    {% elif model.get('attached_node') and graph.nodes.get(model['attached_node']) %}
        {% set attached_node = graph.nodes[model['attached_node']] %}
        {% set target_relation = api.Relation.create(database=attached_node.database, schema=attached_node.schema, identifier=attached_node.alias) %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve a target relation for create_not_null. Pass `relation=` explicitly.") }}
    {% endif %}
    {% if columns is string %}
        {% set resolved_columns = [columns] %}
    {% elif columns is not none %}
        {% set resolved_columns = columns %}
    {% elif column_name is defined and column_name %}
        {% set resolved_columns = [column_name] %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve columns for create_not_null. Pass `columns=` explicitly.") }}
    {% endif %}
    {% for column in resolved_columns %}
        {% do run_query("alter table " ~ target_relation ~ " alter column " ~ column ~ " set not null") %}
    {% endfor %}
    {{ return('') }}
{% endmacro %}


{% macro duckdb__create_foreign_key(columns, pk_relation, pk_columns, fk_relation=none, constraint_name=none, rely=none) %}
    {% if fk_relation is not none %}
        {% set _child_relation = fk_relation %}
    {% elif model.get('attached_node') and graph.nodes.get(model['attached_node']) %}
        {% set attached_node = graph.nodes[model['attached_node']] %}
        {% set _child_relation = api.Relation.create(database=attached_node.database, schema=attached_node.schema, identifier=attached_node.alias) %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve a target relation for create_foreign_key. Pass `fk_relation=` explicitly.") }}
    {% endif %}
    {% if columns is string %}
        {% set _child_columns = [columns] %}
    {% elif columns is not none %}
        {% set _child_columns = columns %}
    {% elif column_name is defined and column_name %}
        {% set _child_columns = [column_name] %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve columns for create_foreign_key. Pass `columns=` explicitly.") }}
    {% endif %}
    {% if pk_relation is none %}
        {{ exceptions.raise_compiler_error("create_foreign_key requires `pk_relation=`.") }}
    {% endif %}
    {% if pk_columns is none %}
        {{ exceptions.raise_compiler_error("create_foreign_key requires `pk_columns=`.") }}
    {% endif %}
    {% do log("DuckDB does not support adding foreign keys via ALTER TABLE; skipping create_foreign_key", info=true) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_primary_key(columns, relation=none, constraint_name=none, rely=none) %}
    {% if relation is not none %}
        {% set target_relation = relation %}
    {% elif model.get('attached_node') and graph.nodes.get(model['attached_node']) %}
        {% set attached_node = graph.nodes[model['attached_node']] %}
        {% set target_relation = api.Relation.create(database=attached_node.database, schema=attached_node.schema, identifier=attached_node.alias) %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve a target relation for create_primary_key. Pass `relation=` explicitly.") }}
    {% endif %}
    {% if columns is string %}
        {% set resolved_columns = [columns] %}
    {% elif columns is not none %}
        {% set resolved_columns = columns %}
    {% elif column_name is defined and column_name %}
        {% set resolved_columns = [column_name] %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve columns for create_primary_key. Pass `columns=` explicitly.") }}
    {% endif %}
    {% set resolved_name = constraint_name or (target_relation.identifier ~ "_" ~ (resolved_columns | join('_')) ~ "_PK") | upper %}
    {% set column_csv = resolved_columns | join(', ') %}
    {% set rely_sql = " rely" if rely else "" %}
    {% do run_query("alter table " ~ target_relation ~ " add constraint " ~ resolved_name ~ " primary key (" ~ column_csv ~ ")" ~ rely_sql) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_unique(columns, relation=none, constraint_name=none, rely=none) %}
    {% if relation is not none %}
        {% set target_relation = relation %}
    {% elif model.get('attached_node') and graph.nodes.get(model['attached_node']) %}
        {% set attached_node = graph.nodes[model['attached_node']] %}
        {% set target_relation = api.Relation.create(database=attached_node.database, schema=attached_node.schema, identifier=attached_node.alias) %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve a target relation for create_unique. Pass `relation=` explicitly.") }}
    {% endif %}
    {% if columns is string %}
        {% set resolved_columns = [columns] %}
    {% elif columns is not none %}
        {% set resolved_columns = columns %}
    {% elif column_name is defined and column_name %}
        {% set resolved_columns = [column_name] %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve columns for create_unique. Pass `columns=` explicitly.") }}
    {% endif %}
    {% set resolved_name = constraint_name or (target_relation.identifier ~ "_" ~ (resolved_columns | join('_')) ~ "_UK") | upper %}
    {% set column_csv = resolved_columns | join(', ') %}
    {% set rely_sql = " rely" if rely else "" %}
    {% do run_query("alter table " ~ target_relation ~ " add constraint " ~ resolved_name ~ " unique (" ~ column_csv ~ ")" ~ rely_sql) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_not_null(columns, relation=none) %}
    {% if relation is not none %}
        {% set target_relation = relation %}
    {% elif model.get('attached_node') and graph.nodes.get(model['attached_node']) %}
        {% set attached_node = graph.nodes[model['attached_node']] %}
        {% set target_relation = api.Relation.create(database=attached_node.database, schema=attached_node.schema, identifier=attached_node.alias) %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve a target relation for create_not_null. Pass `relation=` explicitly.") }}
    {% endif %}
    {% if columns is string %}
        {% set resolved_columns = [columns] %}
    {% elif columns is not none %}
        {% set resolved_columns = columns %}
    {% elif column_name is defined and column_name %}
        {% set resolved_columns = [column_name] %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve columns for create_not_null. Pass `columns=` explicitly.") }}
    {% endif %}
    {% for column in resolved_columns %}
        {% do run_query("alter table " ~ target_relation ~ " modify column " ~ column ~ " set not null") %}
    {% endfor %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_foreign_key(columns, pk_relation, pk_columns, fk_relation=none, constraint_name=none, rely=none) %}
    {% if fk_relation is not none %}
        {% set child_relation = fk_relation %}
    {% elif model.get('attached_node') and graph.nodes.get(model['attached_node']) %}
        {% set attached_node = graph.nodes[model['attached_node']] %}
        {% set child_relation = api.Relation.create(database=attached_node.database, schema=attached_node.schema, identifier=attached_node.alias) %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve a target relation for create_foreign_key. Pass `fk_relation=` explicitly.") }}
    {% endif %}
    {% if columns is string %}
        {% set child_columns = [columns] %}
    {% elif columns is not none %}
        {% set child_columns = columns %}
    {% elif column_name is defined and column_name %}
        {% set child_columns = [column_name] %}
    {% else %}
        {{ exceptions.raise_compiler_error("Could not resolve columns for create_foreign_key. Pass `columns=` explicitly.") }}
    {% endif %}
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
