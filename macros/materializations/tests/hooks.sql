{% macro dbt_data_test_hooks__get_config_value(key, default=none) %}
    {% set candidate_keys = [key] %}
    {% if '_' in key %}
        {% do candidate_keys.append(key | replace('_', '-')) %}
    {% elif '-' in key %}
        {% do candidate_keys.append(key | replace('-', '_')) %}
    {% endif %}

    {% for candidate_key in candidate_keys %}
        {% set raw_value = config.get(candidate_key) %}
        {% if raw_value is not none %}
            {{ return(raw_value) }}
        {% endif %}

        {% if model is mapping and model.get('config') is mapping and candidate_key in model['config'] %}
            {{ return(model['config'][candidate_key]) }}
        {% endif %}

        {% if model is mapping and model.get('unrendered_config') is mapping and candidate_key in model['unrendered_config'] %}
            {{ return(model['unrendered_config'][candidate_key]) }}
        {% endif %}
    {% endfor %}

    {{ return(default) }}
{% endmacro %}


{% macro dbt_data_test_hooks__normalize_hook(raw_hook, default_transaction=true) %}
    {% set hooks = [] %}

    {% if raw_hook is none %}
        {{ return(hooks) }}
    {% elif raw_hook is string %}
        {% do hooks.append(fromjson(make_hook_config(raw_hook, default_transaction))) %}
    {% elif raw_hook is mapping %}
        {% set hook_sql = raw_hook.get('sql') %}
        {% if hook_sql is none %}
            {{ exceptions.raise_compiler_error("Hook dictionaries must include an `sql` key") }}
        {% endif %}
        {% set hook = {
            'sql': hook_sql,
            'transaction': raw_hook.get('transaction', default_transaction)
        } %}
        {% do hooks.append(hook) %}
    {% elif raw_hook is iterable %}
        {% for item in raw_hook %}
            {% for normalized in dbt_data_test_hooks__normalize_hook(item, default_transaction) %}
                {% do hooks.append(normalized) %}
            {% endfor %}
        {% endfor %}
    {% else %}
        {{ exceptions.raise_compiler_error("Unsupported hook value: " ~ raw_hook) }}
    {% endif %}

    {{ return(hooks) }}
{% endmacro %}


{% macro dbt_data_test_hooks__collect_test_hooks() %}
    {% set pre_hooks = dbt_data_test_hooks__normalize_hook(dbt_data_test_hooks__get_config_value('pre_hook', [])) %}
    {% set post_hooks = dbt_data_test_hooks__normalize_hook(dbt_data_test_hooks__get_config_value('post_hook', [])) %}
    {% set post_hook_always = dbt_data_test_hooks__normalize_hook(dbt_data_test_hooks__get_config_value('post_hook_always', [])) %}
    {% set post_hook_on_pass = dbt_data_test_hooks__normalize_hook(dbt_data_test_hooks__get_config_value('post_hook_on_pass', [])) %}
    {% set post_hook_on_fail = dbt_data_test_hooks__normalize_hook(dbt_data_test_hooks__get_config_value('post_hook_on_fail', [])) %}

    {{ return({
        'pre_hooks': pre_hooks,
        'post_hooks_always': post_hooks + post_hook_always,
        'post_hooks_on_pass': post_hook_on_pass,
        'post_hooks_on_fail': post_hook_on_fail
    }) }}
{% endmacro %}


{% macro dbt_data_test_hooks__test_status_from_main_result() %}
    {% set main_result = load_result('main') %}
    {% if main_result is none or main_result['table'] is none or (main_result['table'].rows | length) == 0 %}
        {{ return('fail') }}
    {% endif %}

    {% set row = main_result['table'].rows[0] %}
    {% set failures = row['failures'] | int %}
    {% set should_warn = row['should_warn'] %}
    {% set should_error = row['should_error'] %}

    {% if failures == 0 and not should_warn and not should_error %}
        {{ return('pass') }}
    {% endif %}

    {{ return('fail') }}
{% endmacro %}
