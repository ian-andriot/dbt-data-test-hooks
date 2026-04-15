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

    {# Generic and source tests usually carry the tested node as `attached_node`. #}
    {% set attached_node = none %}
    {% if model.get('attached_node') %}
        {% if graph.nodes.get(model['attached_node']) %}
            {% set attached_node = graph.nodes[model['attached_node']] %}
        {% elif graph.sources.get(model['attached_node']) %}
            {% set attached_node = graph.sources[model['attached_node']] %}
        {% endif %}
    {% endif %}

    {# Singular tests have no attached node, so fall back to the first non-test dependency. #}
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

    {# Source-only singular tests may only expose parsed source references. #}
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

    {# Generic tests can store their column argument in test metadata instead of context. #}
    {% if model.get('test_metadata') and model['test_metadata'].get('kwargs') and model['test_metadata']['kwargs'].get('column_name') %}
        {{ return([model['test_metadata']['kwargs']['column_name']]) }}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve columns for " ~ macro_name ~ ". Pass `columns=` explicitly.") }}
{% endmacro %}


{% macro resolve_accepted_values(values=none, macro_name='constraint helper') %}
    {% if values is not none %}
        {{ return(values) }}
    {% endif %}

    {# accepted_values exposes `values` through test metadata when called from a hook. #}
    {% if model.get('test_metadata') and model['test_metadata'].get('kwargs') and model['test_metadata']['kwargs'].get('values') is not none %}
        {{ return(model['test_metadata']['kwargs']['values']) }}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve accepted values for " ~ macro_name ~ ". Pass `values=` explicitly or call the helper from an accepted_values test.") }}
{% endmacro %}


{% macro constraint_column_csv(columns) %}
    {% set quoted_columns = [] %}
    {% for column in columns %}
        {% do quoted_columns.append(adapter.quote_as_configured(column, 'identifier')) %}
    {% endfor %}
    {{ return(quoted_columns | join(', ')) }}
{% endmacro %}


{% macro default_constraint_name(relation, columns, suffix, fallback='constraint') %}
    {% set name_component = (columns | join('_')) if (columns | length) > 0 else fallback %}
    {{ return((relation.identifier ~ "_" ~ name_component ~ "_" ~ suffix) | upper) }}
{% endmacro %}


{% macro check_literal(value) %}
    {{ return(adapter.dispatch('check_literal', 'data_test_hooks')(value)) }}
{% endmacro %}


{% macro default__check_literal(value) %}
    {% if value is none %}
        {{ return('null') }}
    {% elif value is boolean %}
        {{ return('true' if value else 'false') }}
    {% elif value is number %}
        {{ return(value | string) }}
    {% else %}
        {{ return("'" ~ (value | string | replace("'", "''")) ~ "'") }}
    {% endif %}
{% endmacro %}


{% macro resolve_check_expression(expression=none, columns=none, values=none, macro_name='create_check') %}
    {% if expression is not none %}
        {# Raw expressions are caller-owned SQL; only inferred accepted_values checks are built here. #}
        {{ return(expression) }}
    {% endif %}

    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, macro_name) %}
    {% if resolved_columns | length != 1 %}
        {{ exceptions.raise_compiler_error(macro_name ~ " can infer an accepted_values check expression for one column only. Pass `expression=` explicitly for multi-column checks.") }}
    {% endif %}

    {% set resolved_values = data_test_hooks.resolve_accepted_values(values, macro_name) %}
    {% if resolved_values | length == 0 %}
        {{ exceptions.raise_compiler_error(macro_name ~ " requires at least one accepted value when inferring a CHECK expression.") }}
    {% endif %}
    {% set sql_values = [] %}
    {% for value in resolved_values %}
        {% do sql_values.append(data_test_hooks.check_literal(value)) %}
    {% endfor %}

    {{ return(adapter.quote_as_configured(resolved_columns[0], 'identifier') ~ " in (" ~ (sql_values | join(', ')) ~ ")") }}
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
