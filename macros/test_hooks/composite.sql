{% test composite(model, tests, column_name=none) %}
    {% if tests is none or tests | length == 0 %}
        {{ exceptions.raise_compiler_error("Composite `tests` must include at least one child test.") }}
    {% endif %}

    {% for child_test in tests %}
        {% set normalized_test = data_test_hooks.normalize_composite_test(child_test) %}
        {% set test_sql = data_test_hooks.composite_test_sql(model, normalized_test, column_name) %}
        {% set test_name = data_test_hooks.composite_test_label(normalized_test, loop.index) %}
        select
            '{{ test_name | replace("'", "''") }}' as test_name,
            count(*) as failures
        from (
            {{ test_sql }}
        ) as data_test_hooks_composite_failures
        having count(*) > 0
        {% if not loop.last %}
        union all
        {% endif %}
    {% endfor %}
{% endtest %}


{% macro normalize_composite_test(child_test) %}
    {% if child_test is string %}
        {{ return({
            'name': child_test,
            'test': data_test_hooks.composite_test_name(child_test),
            'package': data_test_hooks.composite_test_package(child_test),
            'arguments': {}
        }) }}
    {% endif %}

    {% if child_test.get('query') is not none %}
        {% set query_config = child_test.get('query') %}
        {% if query_config is string %}
            {% if query_config | trim == '' %}
                {{ exceptions.raise_compiler_error("Composite `query` child tests require a non-empty SQL string.") }}
            {% endif %}
            {{ return({
                'type': 'query',
                'name': 'query',
                'query': query_config
            }) }}
        {% endif %}
        {{ return({
            'type': 'query',
            'name': query_config.get('name') or 'query',
            'query': query_config.get('sql') or query_config.get('query'),
            'column_name': query_config.get('column_name')
        }) }}
    {% endif %}

    {% if child_test.get('test') is not none or child_test.get('macro') is not none %}
        {{ return(child_test) }}
    {% endif %}

    {% set normalized = namespace(value=none) %}
    {% for test_name, test_config in child_test.items() %}
        {% if normalized.value is none %}
            {% set config = test_config or {} %}
            {% if config.get('config') is not none %}
                {{ exceptions.raise_compiler_error("Composite child tests do not support nested `config:`. Put config on the composite test itself.") }}
            {% endif %}
            {% set arguments = config.get('arguments') or {} %}
            {% for key, value in config.items() %}
                {% if key not in ['arguments', 'config', 'name', 'package'] and arguments.get(key) is none %}
                    {% do arguments.update({key: value}) %}
                {% endif %}
            {% endfor %}
            {% set normalized.value = {
                'name': config.get('name') or test_name,
                'test': data_test_hooks.composite_test_name(test_name),
                'package': config.get('package') or data_test_hooks.composite_test_package(test_name),
                'arguments': arguments
            } %}
            {% if config.get('column_name') is not none and normalized.value['arguments'].get('column_name') is none %}
                {% do normalized.value['arguments'].update({'column_name': config.get('column_name')}) %}
            {% endif %}
        {% endif %}
    {% endfor %}

    {% if normalized.value is none %}
        {{ exceptions.raise_compiler_error("Composite `tests` entries must contain generic data test definitions.") }}
    {% endif %}
    {{ return(normalized.value) }}
{% endmacro %}


{% macro composite_test_name(test_name) %}
    {% set parts = (test_name | string).split('.') %}
    {{ return(parts[-1]) }}
{% endmacro %}


{% macro composite_test_package(test_name) %}
    {% set parts = (test_name | string).split('.') %}
    {% if parts | length > 1 %}
        {{ return(parts[0]) }}
    {% endif %}
    {{ return(none) }}
{% endmacro %}


{% macro composite_test_label(child_test, index) %}
    {{ return(child_test.get('name') or child_test.get('test') or child_test.get('macro') or ('test_' ~ index)) }}
{% endmacro %}


{% macro composite_test_sql(model, child_test, outer_column_name=none) %}
    {% if child_test.get('type') == 'query' %}
        {{ return(data_test_hooks.composite_query_test_sql(model, child_test, outer_column_name)) }}
    {% endif %}

    {% set macro_name = data_test_hooks.resolve_composite_test_macro_name(child_test) %}
    {% set test_macro = data_test_hooks.resolve_composite_test_macro(child_test, macro_name) %}
    {% set kwargs = child_test.get('arguments') or {} %}
    {% if child_test.get('column_name') is not none and kwargs.get('column_name') is none %}
        {% do kwargs.update({'column_name': child_test.get('column_name')}) %}
    {% elif outer_column_name is not none and kwargs.get('column_name') is none %}
        {% do kwargs.update({'column_name': outer_column_name}) %}
    {% endif %}

    {% if test_macro is none or test_macro is undefined %}
        {% set builtin_sql = data_test_hooks.composite_builtin_test_sql(model, macro_name, kwargs) %}
        {% if builtin_sql is not none %}
            {{ return(builtin_sql) }}
        {% endif %}
        {% set package_sql = data_test_hooks.composite_package_test_sql(model, child_test.get('package'), macro_name, kwargs) %}
        {% if package_sql is not none %}
            {{ return(package_sql) }}
        {% endif %}
        {{ exceptions.raise_compiler_error("Could not find generic test macro `" ~ macro_name ~ "` for composite child test `" ~ data_test_hooks.composite_test_label(child_test, 0) ~ "`. Built-in dbt tests supported by composite are not_null, unique, accepted_values, and relationships.") }}
    {% endif %}

    {{ return(test_macro(model, **kwargs)) }}
{% endmacro %}


{% macro composite_query_test_sql(model, child_test, outer_column_name=none) %}
    {% set query_sql = child_test.get('query') %}
    {% if query_sql is none or query_sql | trim == '' %}
        {{ exceptions.raise_compiler_error("Composite `query` child tests require a non-empty `sql` value.") }}
    {% endif %}

    {% set column_name = child_test.get('column_name') or outer_column_name %}
    {% set rendered_sql = query_sql | replace('__model__', model | string) | replace('{{ model }}', model | string) | replace('{{model}}', model | string) %}
    {% if column_name is not none %}
        {% set rendered_sql = rendered_sql | replace('__column_name__', column_name | string) | replace('{{ column_name }}', column_name | string) | replace('{{column_name}}', column_name | string) %}
    {% endif %}

    {{ return(rendered_sql) }}
{% endmacro %}


{% macro resolve_composite_test_macro_name(child_test) %}
    {% set raw_name = child_test.get('macro') or child_test.get('test') %}
    {% if raw_name is none %}
        {{ exceptions.raise_compiler_error("Composite child tests require `test:` or `macro:`.") }}
    {% endif %}
    {% set raw_name = raw_name | string %}
    {% if raw_name.startswith('test_') %}
        {{ return(raw_name) }}
    {% endif %}
    {{ return('test_' ~ raw_name) }}
{% endmacro %}


{% macro resolve_composite_test_macro(child_test, macro_name) %}
    {% set resolved = namespace(macro=context.get(macro_name)) %}
    {% set namespaces = [] %}
    {% if child_test.get('package') is not none %}
        {% do namespaces.append(child_test.get('package')) %}
    {% endif %}
    {% do namespaces.append('dbt') %}
    {% do namespaces.append(project_name) %}
    {% do namespaces.append('data_test_hooks') %}

    {% for namespace_name in namespaces %}
        {% if resolved.macro is none or resolved.macro is undefined %}
            {% set namespace_value = context.get(namespace_name) %}
            {% if namespace_value is not none %}
                {% set candidate = namespace_value | attr(macro_name) %}
                {% if candidate is not undefined %}
                    {% set resolved.macro = candidate %}
                {% endif %}
            {% endif %}
        {% endif %}
    {% endfor %}

    {{ return(resolved.macro) }}
{% endmacro %}


{% macro composite_builtin_test_sql(model, macro_name, kwargs) %}
    {% if macro_name == 'test_not_null' %}
        {{ return(adapter.dispatch('test_not_null', 'dbt')(model, **kwargs)) }}
    {% elif macro_name == 'test_unique' %}
        {{ return(adapter.dispatch('test_unique', 'dbt')(model, **kwargs)) }}
    {% elif macro_name == 'test_accepted_values' %}
        {{ return(adapter.dispatch('test_accepted_values', 'dbt')(model, **kwargs)) }}
    {% elif macro_name == 'test_relationships' %}
        {{ return(adapter.dispatch('test_relationships', 'dbt')(model, **kwargs)) }}
    {% endif %}
    {{ return(none) }}
{% endmacro %}


{% macro composite_package_test_sql(model, package_name, macro_name, kwargs) %}
    {% if package_name == 'dbt_utils' and macro_name == 'test_expression_is_true' %}
        {{ return(adapter.dispatch('test_expression_is_true', 'dbt_utils')(model, **kwargs)) }}
    {% endif %}
    {{ return(none) }}
{% endmacro %}
