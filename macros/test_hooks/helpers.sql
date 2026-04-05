{% macro dbt_data_test_hooks__resolve_target_relation(relation=none) %}
    {% if relation is not none %}
        {{ return(relation) }}
    {% endif %}

    {% if model.get('attached_node') %}
        {% set attached_node = graph.nodes.get(model['attached_node']) %}
        {% if attached_node %}
            {{ return(api.Relation.create(
                database=attached_node.database,
                schema=attached_node.schema,
                identifier=attached_node.alias
            )) }}
        {% endif %}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve a target relation for this test hook. Pass `relation=` explicitly.") }}
{% endmacro %}


{% macro dbt_data_test_hooks__audit_schema_name(base_schema=none) %}
    {% set schema_name = base_schema or schema %}
    {{ return(schema_name ~ '_dbt_test__audit') }}
{% endmacro %}


{% macro wait_for_tests_completion(test_names, max_attempts=60, poll_interval=1, audit_schema=none, database_name=none) %}
    {% set names = test_names if test_names is iterable and (test_names is not string) else [test_names] %}
    {% set target_schema = audit_schema or schema %}
    {% set target_database = database_name or database %}

    {% for _ in range(max_attempts) %}
        {% set unresolved = [] %}
        {% for test_name in names %}
            {% set relation = adapter.get_relation(database=target_database, schema=target_schema, identifier=test_name) %}
            {% if relation is none %}
                {% do unresolved.append(test_name) %}
            {% endif %}
        {% endfor %}

        {% if unresolved | length == 0 %}
            {{ return('') }}
        {% endif %}

    {% endfor %}

    {{ exceptions.raise_compiler_error("Timed out waiting for test audit relations: " ~ (names | join(', '))) }}
{% endmacro %}
