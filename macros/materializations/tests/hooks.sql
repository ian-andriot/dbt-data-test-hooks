{% macro data_test_hooks__test_meta(model) %}
  {% set meta = config.get('meta') %}
  {% if meta is none and model.get('config') is mapping %}
      {% set meta = model['config'].get('meta') %}
  {% endif %}
  {% if meta is none and model.get('unrendered_config') is mapping %}
      {% set meta = model['unrendered_config'].get('meta') %}
  {% endif %}
  {{ return(meta if meta is mapping else {}) }}
{% endmacro %}

{% macro data_test_hooks__resolve_test_hook(meta, key) %}
  {% for candidate_key in [key, key | replace('_', '-')] %}
      {% if meta is mapping and candidate_key in meta and meta[candidate_key] is not none %}
          {{ return(meta[candidate_key]) }}
      {% endif %}
  {% endfor %}
  {{ return(none) }}
{% endmacro %}

{% macro data_test_hooks__resolve_test_post_hook(meta) %}
  {% set raw_post_hook = data_test_hooks.data_test_hooks__resolve_test_hook(meta, 'test_post_hook') %}
  {% if raw_post_hook is mapping and 'sql' not in raw_post_hook and 'transaction' not in raw_post_hook %}
      {% set resolved = {} %}
      {% for key_name in ['always', 'on_pass', 'on_fail'] %}
          {% set value = namespace(item=none) %}
          {% for candidate_key in [key_name, key_name | replace('_', '-')] %}
              {% if value.item is none and candidate_key in raw_post_hook and raw_post_hook[candidate_key] is not none %}
                  {% set value.item = raw_post_hook[candidate_key] %}
              {% endif %}
          {% endfor %}
          {% do resolved.update({key_name: value.item}) %}
      {% endfor %}
      {{ return(resolved) }}
  {% endif %}
  {{ return({'always': raw_post_hook, 'on_pass': none, 'on_fail': none}) }}
{% endmacro %}

{% macro data_test_hooks__normalize_test_hooks(raw_hooks) %}
  {% set hooks = [] %}
  {% if raw_hooks is string %}
      {% do hooks.append(fromjson(make_hook_config(raw_hooks, true))) %}
  {% elif raw_hooks is mapping %}
      {% do hooks.append({'sql': raw_hooks.get('sql'), 'transaction': raw_hooks.get('transaction', true)}) %}
  {% elif raw_hooks is iterable %}
      {% for hook in raw_hooks %}
          {% if hook is string %}
              {% do hooks.append(fromjson(make_hook_config(hook, true))) %}
          {% elif hook is mapping %}
              {% do hooks.append({'sql': hook.get('sql'), 'transaction': hook.get('transaction', true)}) %}
          {% endif %}
      {% endfor %}
  {% endif %}
  {{ return(hooks) }}
{% endmacro %}

{% macro data_test_hooks__resolved_test_post_hooks(always_hooks, pass_hooks, fail_hooks, main_result) %}
  {% set post_hooks = always_hooks %}
  {% set row = main_result['table'].rows[0] if main_result and main_result['table'] and (main_result['table'].rows | length) > 0 else none %}
  {% set failures = row[0] | int if row else none %}
  {% set should_warn = row[1] if row else none %}
  {% set should_error = row[2] if row else none %}
  {% set test_status = 'pass' if row and failures == 0 and not should_warn and not should_error else 'fail' %}
  {% if test_status == 'pass' %}
      {% set post_hooks = post_hooks + pass_hooks %}
  {% else %}
      {% set post_hooks = post_hooks + fail_hooks %}
  {% endif %}
  {{ return(post_hooks) }}
{% endmacro %}
