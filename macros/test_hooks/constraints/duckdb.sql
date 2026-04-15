{% macro duckdb__create_primary_key(columns, relation=none, constraint_name=none, rely=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_primary_key') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_primary_key') %}
    {% if not data_test_hooks.duckdb__primary_key_exists(target_relation) %}
        {% do run_query("alter table " ~ target_relation ~ " add primary key (" ~ data_test_hooks.constraint_column_csv(resolved_columns) ~ ")") %}
    {% endif %}
    {{ return('') }}
{% endmacro %}


{% macro duckdb__create_unique(columns, relation=none, constraint_name=none, rely=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_unique') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_unique') %}
    {% set index_name = adapter.quote_as_configured(constraint_name or (data_test_hooks.default_constraint_name(target_relation, resolved_columns, 'uk') | lower), 'identifier') %}
    {% do run_query("create unique index if not exists " ~ index_name ~ " on " ~ target_relation ~ " (" ~ data_test_hooks.constraint_column_csv(resolved_columns) ~ ")") %}
    {{ return('') }}
{% endmacro %}


{% macro duckdb__create_not_null(columns, relation=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_not_null') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_not_null') %}
    {% for column in resolved_columns %}
        {% do run_query("alter table " ~ target_relation ~ " alter column " ~ adapter.quote_as_configured(column, 'identifier') ~ " set not null") %}
    {% endfor %}
    {{ return('') }}
{% endmacro %}


{% macro duckdb__create_check(expression=none, relation=none, constraint_name=none, columns=none, values=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_check') %}
    {% set resolved_expression = data_test_hooks.resolve_check_expression(expression, columns, values, 'create_check') %}
    {% set result = run_query("select count(*) as failures from " ~ target_relation ~ " where not (" ~ resolved_expression ~ ")") %}
    {% set failure_count = result.columns[0].values()[0] if execute and result else 0 %}
    {% if failure_count > 0 %}
        {{ exceptions.raise_compiler_error("create_check validation failed for " ~ target_relation ~ ": " ~ failure_count ~ " row(s) violate `" ~ resolved_expression ~ "`.") }}
    {% endif %}
    {% do log("DuckDB does not support adding CHECK constraints via alter table; create_check validated existing rows and skipped persistent constraint creation.", info=true) %}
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


{% macro duckdb__primary_key_exists(relation) %}
    {% set result = run_query(
        "select count(*) as constraint_count from information_schema.table_constraints "
        ~ "where table_name = " ~ data_test_hooks.sql_string_literal(relation.identifier)
        ~ " and table_schema = " ~ data_test_hooks.sql_string_literal(relation.schema)
        ~ " and constraint_type = 'PRIMARY KEY'"
    ) %}
    {{ return((result.columns[0].values()[0] if execute and result else 0) > 0) }}
{% endmacro %}
