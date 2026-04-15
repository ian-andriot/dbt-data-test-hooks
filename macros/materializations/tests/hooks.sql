{% macro test_meta(model) %}
  {% set meta = config.get('meta') %}
  {% if meta is none and model.get('config') is mapping %}
      {% set meta = model['config'].get('meta') %}
  {% endif %}
  {% if meta is none and model.get('unrendered_config') is mapping %}
      {% set meta = model['unrendered_config'].get('meta') %}
  {% endif %}
  {{ return(meta if meta is mapping else {}) }}
{% endmacro %}

{% macro resolve_test_hook(meta, key) %}
  {% for candidate_key in [key, key | replace('_', '-')] %}
      {% if meta is mapping and candidate_key in meta and meta[candidate_key] is not none %}
          {{ return(meta[candidate_key]) }}
      {% endif %}
  {% endfor %}
  {{ return(none) }}
{% endmacro %}

{% macro resolve_test_post_hook(meta) %}
  {% set raw_post_hook = data_test_hooks.resolve_test_hook(meta, 'test_post_hook') %}
  {% if raw_post_hook is mapping and 'sql' not in raw_post_hook and 'transaction' not in raw_post_hook %}
      {% set allowed_keys = ['always', 'on_pass', 'on-pass', 'on_fail', 'on-fail'] %}
      {% for key_name in raw_post_hook.keys() %}
          {% if key_name not in allowed_keys %}
              {{ exceptions.raise_compiler_error("test_post_hook only supports `always`, `on_pass`, and `on_fail` buckets. Got `" ~ key_name ~ "`.") }}
          {% endif %}
      {% endfor %}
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

{% macro normalize_test_hook_mapping(raw_hook, context_name) %}
  {% set allowed_keys = ['sql', 'transaction'] %}
  {% for key_name in raw_hook.keys() %}
      {% if key_name not in allowed_keys %}
          {{ exceptions.raise_compiler_error(context_name ~ " hook dict only supports `sql` and `transaction`. Got `" ~ key_name ~ "`.") }}
      {% endif %}
  {% endfor %}
  {% set hook_sql = raw_hook.get('sql') %}
  {% if hook_sql is not string or (hook_sql | trim) == '' %}
      {{ exceptions.raise_compiler_error(context_name ~ " hook dict requires a non-empty string `sql` value.") }}
  {% endif %}
  {% if raw_hook.get('transaction') is not none and raw_hook.get('transaction') is not boolean %}
      {{ exceptions.raise_compiler_error(context_name ~ " hook dict `transaction` value must be true or false.") }}
  {% endif %}
  {{ return({'sql': hook_sql, 'transaction': raw_hook.get('transaction', true)}) }}
{% endmacro %}

{% macro normalize_test_hooks(raw_hooks) %}
  {% set hooks = [] %}
  {% if raw_hooks is none %}
      {{ return(hooks) }}
  {% elif raw_hooks is string %}
      {% if (raw_hooks | trim) == '' %}
          {{ exceptions.raise_compiler_error("Test hook SQL must be a non-empty string.") }}
      {% endif %}
      {% do hooks.append(fromjson(make_hook_config(raw_hooks, true))) %}
  {% elif raw_hooks is mapping %}
      {% do hooks.append(data_test_hooks.normalize_test_hook_mapping(raw_hooks, 'Test')) %}
  {% elif raw_hooks is iterable %}
      {% for hook in raw_hooks %}
          {% if hook is string %}
              {% if (hook | trim) == '' %}
                  {{ exceptions.raise_compiler_error("Test hook SQL must be a non-empty string.") }}
              {% endif %}
              {% do hooks.append(fromjson(make_hook_config(hook, true))) %}
          {% elif hook is mapping %}
              {% do hooks.append(data_test_hooks.normalize_test_hook_mapping(hook, 'Test')) %}
          {% else %}
              {{ exceptions.raise_compiler_error("Test hook lists only support SQL strings and hook dicts.") }}
          {% endif %}
      {% endfor %}
  {% else %}
      {{ exceptions.raise_compiler_error("Test hooks must be a SQL string, hook dict, or list of those values.") }}
  {% endif %}
  {{ return(hooks) }}
{% endmacro %}

{% macro resolved_test_post_hooks(always_hooks, pass_hooks, fail_hooks, main_result) %}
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
