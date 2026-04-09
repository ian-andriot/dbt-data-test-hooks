{% macro wait_for_tests(test_names, max_attempts=60, poll_interval=1, audit_schema=none, database_name=none) %}
    {{ return(adapter.dispatch('wait_for_tests', 'data_test_hooks')(test_names, max_attempts, poll_interval, audit_schema, database_name)) }}
{% endmacro %}


{% macro default__wait_for_tests(test_names, max_attempts=60, poll_interval=1, audit_schema=none, database_name=none) %}
    {{ exceptions.raise_compiler_error("wait_for_tests is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro snowflake__wait_for_tests(test_names, max_attempts=60, poll_interval=1, audit_schema=none, database_name=none) %}
    {{ exceptions.raise_compiler_error("wait_for_tests is not implemented for Snowflake. Use a singular test or higher-level orchestration instead.") }}
{% endmacro %}


{% macro duckdb__wait_for_tests(test_names, max_attempts=60, poll_interval=1, audit_schema=none, database_name=none) %}
    {% set names = test_names if test_names is iterable and (test_names is not string) else [test_names] %}
    {% set target_schema = audit_schema or schema %}
    {% set target_database = database_name or database %}
    {% set sleep_seconds = poll_interval | float %}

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

        {% if not loop.last and sleep_seconds > 0 %}
            {% do run_query("select pg_sleep(" ~ sleep_seconds ~ ")") %}
        {% endif %}

    {% endfor %}

    {{ exceptions.raise_compiler_error("Timed out waiting for test audit relations: " ~ (names | join(', '))) }}
{% endmacro %}
