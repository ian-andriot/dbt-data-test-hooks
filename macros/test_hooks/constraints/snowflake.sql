{% macro snowflake__create_primary_key(columns, relation=none, constraint_name=none, rely=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_primary_key') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_primary_key') %}
    {% set raw_name = constraint_name or data_test_hooks.default_constraint_name(target_relation, resolved_columns, 'PK') %}
    {% set resolved_name = adapter.quote_as_configured(raw_name, 'identifier') %}
    {% set rely_sql = " rely" if rely else "" %}
    {% do run_query(data_test_hooks.snowflake__ignore_existing_named_constraint_sql("alter table " ~ target_relation ~ " add constraint " ~ resolved_name ~ " primary key (" ~ data_test_hooks.constraint_column_csv(resolved_columns) ~ ")" ~ rely_sql, target_relation, raw_name)) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_unique(columns, relation=none, constraint_name=none, rely=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_unique') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_unique') %}
    {% set raw_name = constraint_name or data_test_hooks.default_constraint_name(target_relation, resolved_columns, 'UK') %}
    {% set resolved_name = adapter.quote_as_configured(raw_name, 'identifier') %}
    {% set rely_sql = " rely" if rely else "" %}
    {% do run_query(data_test_hooks.snowflake__ignore_existing_named_constraint_sql("alter table " ~ target_relation ~ " add constraint " ~ resolved_name ~ " unique (" ~ data_test_hooks.constraint_column_csv(resolved_columns) ~ ")" ~ rely_sql, target_relation, raw_name)) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_not_null(columns, relation=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_not_null') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_not_null') %}
    {% for column in resolved_columns %}
        {% do run_query(data_test_hooks.snowflake__ignore_existing_column_state_sql("alter table " ~ target_relation ~ " modify column " ~ adapter.quote_as_configured(column, 'identifier') ~ " set not null")) %}
    {% endfor %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__create_check(expression=none, relation=none, constraint_name=none, columns=none, values=none) %}
    {% set target_relation = data_test_hooks.resolve_graph_target_relation(relation, 'target relation for create_check') %}
    {% set resolved_expression = data_test_hooks.resolve_check_expression(expression, columns, values, 'create_check') %}
    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, 'create_check') if expression is none else [] %}
    {% set raw_name = constraint_name or data_test_hooks.default_constraint_name(target_relation, resolved_columns, 'CK', 'check') %}
    {% set resolved_name = adapter.quote_as_configured(raw_name, 'identifier') %}
    {% do run_query(data_test_hooks.snowflake__ignore_existing_named_constraint_sql("alter table " ~ target_relation ~ " add constraint " ~ resolved_name ~ " check (" ~ resolved_expression ~ ") enable novalidate", target_relation, raw_name)) %}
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
    {% set raw_name = constraint_name or data_test_hooks.default_constraint_name(child_relation, child_columns, 'FK') %}
    {% set resolved_name = adapter.quote_as_configured(raw_name, 'identifier') %}
    {% set rely_sql = " rely" if rely else "" %}
    {% do run_query(data_test_hooks.snowflake__ignore_existing_named_constraint_sql("alter table " ~ child_relation ~ " add constraint " ~ resolved_name ~ " foreign key (" ~ data_test_hooks.constraint_column_csv(child_columns) ~ ") references " ~ pk_relation ~ " (" ~ data_test_hooks.constraint_column_csv(resolved_pk_columns) ~ ")" ~ rely_sql, child_relation, raw_name)) %}
    {{ return('') }}
{% endmacro %}


{% macro snowflake__ignore_existing_named_constraint_sql(statement_sql, relation, constraint_name) %}
    {% set escaped_statement = statement_sql | replace("'", "''") %}
    {% set escaped_constraint_name = constraint_name | upper | replace("'", "''") %}
    {% set information_schema = relation.include(identifier=false, schema=false) ~ ".information_schema.table_constraints" %}
    {% set sql %}
execute immediate $$
declare
    existing_constraint_count integer default 0;
begin
    select count(*)
    into :existing_constraint_count
    from {{ information_schema }}
    where upper(table_schema) = {{ data_test_hooks.sql_string_literal(relation.schema | upper) }}
      and upper(table_name) = {{ data_test_hooks.sql_string_literal(relation.identifier | upper) }}
      and upper(constraint_name) = {{ data_test_hooks.sql_string_literal(constraint_name | upper) }};

    if (existing_constraint_count > 0) then
        return 'constraint helper skipped existing named constraint';
    end if;

    execute immediate '{{ escaped_statement }}';
exception
    when statement_error then
        if (sqlerrm ilike '%constraint ''{{ escaped_constraint_name }}'' already exists%') then
            return 'constraint helper skipped existing named constraint';
        end if;
        raise;
end;
$$
    {% endset %}
    {{ return(sql) }}
{% endmacro %}


{% macro snowflake__ignore_existing_column_state_sql(statement_sql) %}
    {% set escaped_statement = statement_sql | replace("'", "''") %}
    {% set sql %}
execute immediate $$
begin
    execute immediate '{{ escaped_statement }}';
exception
    when statement_error then
        if (sqlerrm ilike '%already has%') then
            return 'constraint helper skipped existing column state';
        end if;
        raise;
end;
$$
    {% endset %}
    {{ return(sql) }}
{% endmacro %}
