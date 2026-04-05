{%- materialization test, default -%}

  {% set relations = [] %}
  {% set limit = config.get('limit') %}
  {% set sql_header = config.get('sql_header') if flags.REQUIRE_SQL_HEADER_IN_TEST_CONFIGS else none %}

  {% set raw_pre_hooks = config.get('pre_hook') %}
  {% if raw_pre_hooks is none and model.get('config') is mapping %}
      {% set raw_pre_hooks = model['config'].get('pre_hook', model['config'].get('pre-hook')) %}
  {% endif %}
  {% if raw_pre_hooks is none and model.get('unrendered_config') is mapping %}
      {% set raw_pre_hooks = model['unrendered_config'].get('pre_hook', model['unrendered_config'].get('pre-hook')) %}
  {% endif %}

  {% set raw_post_hooks = config.get('post_hook') %}
  {% if raw_post_hooks is none and model.get('config') is mapping %}
      {% set raw_post_hooks = model['config'].get('post_hook', model['config'].get('post-hook')) %}
  {% endif %}
  {% if raw_post_hooks is none and model.get('unrendered_config') is mapping %}
      {% set raw_post_hooks = model['unrendered_config'].get('post_hook', model['unrendered_config'].get('post-hook')) %}
  {% endif %}

  {% set raw_post_hooks_always = config.get('post_hook_always') %}
  {% if raw_post_hooks_always is none and model.get('config') is mapping %}
      {% set raw_post_hooks_always = model['config'].get('post_hook_always', model['config'].get('post-hook-always')) %}
  {% endif %}
  {% if raw_post_hooks_always is none and model.get('unrendered_config') is mapping %}
      {% set raw_post_hooks_always = model['unrendered_config'].get('post_hook_always', model['unrendered_config'].get('post-hook-always')) %}
  {% endif %}

  {% set raw_post_hooks_on_pass = config.get('post_hook_on_pass') %}
  {% if raw_post_hooks_on_pass is none and model.get('config') is mapping %}
      {% set raw_post_hooks_on_pass = model['config'].get('post_hook_on_pass', model['config'].get('post-hook-on-pass')) %}
  {% endif %}
  {% if raw_post_hooks_on_pass is none and model.get('unrendered_config') is mapping %}
      {% set raw_post_hooks_on_pass = model['unrendered_config'].get('post_hook_on_pass', model['unrendered_config'].get('post-hook-on-pass')) %}
  {% endif %}

  {% set raw_post_hooks_on_fail = config.get('post_hook_on_fail') %}
  {% if raw_post_hooks_on_fail is none and model.get('config') is mapping %}
      {% set raw_post_hooks_on_fail = model['config'].get('post_hook_on_fail', model['config'].get('post-hook-on-fail')) %}
  {% endif %}
  {% if raw_post_hooks_on_fail is none and model.get('unrendered_config') is mapping %}
      {% set raw_post_hooks_on_fail = model['unrendered_config'].get('post_hook_on_fail', model['unrendered_config'].get('post-hook-on-fail')) %}
  {% endif %}

  {% set pre_hooks_ns = namespace(value=[]) %}
  {% if raw_pre_hooks is string %}
      {% do pre_hooks_ns.value.append(fromjson(make_hook_config(raw_pre_hooks, true))) %}
  {% elif raw_pre_hooks is mapping %}
      {% do pre_hooks_ns.value.append({'sql': raw_pre_hooks.get('sql'), 'transaction': raw_pre_hooks.get('transaction', true)}) %}
  {% elif raw_pre_hooks is iterable %}
      {% for hook in raw_pre_hooks %}
          {% if hook is string %}
              {% do pre_hooks_ns.value.append(fromjson(make_hook_config(hook, true))) %}
          {% elif hook is mapping %}
              {% do pre_hooks_ns.value.append({'sql': hook.get('sql'), 'transaction': hook.get('transaction', true)}) %}
          {% endif %}
      {% endfor %}
  {% endif %}
  {% set pre_hooks = pre_hooks_ns.value %}

  {% set post_hooks_always_ns = namespace(value=[]) %}
  {% for raw_hooks in [raw_post_hooks, raw_post_hooks_always] %}
      {% if raw_hooks is string %}
          {% do post_hooks_always_ns.value.append(fromjson(make_hook_config(raw_hooks, true))) %}
      {% elif raw_hooks is mapping %}
          {% do post_hooks_always_ns.value.append({'sql': raw_hooks.get('sql'), 'transaction': raw_hooks.get('transaction', true)}) %}
      {% elif raw_hooks is iterable %}
          {% for hook in raw_hooks %}
              {% if hook is string %}
                  {% do post_hooks_always_ns.value.append(fromjson(make_hook_config(hook, true))) %}
              {% elif hook is mapping %}
                  {% do post_hooks_always_ns.value.append({'sql': hook.get('sql'), 'transaction': hook.get('transaction', true)}) %}
              {% endif %}
          {% endfor %}
      {% endif %}
  {% endfor %}

  {% set post_hooks_on_pass_ns = namespace(value=[]) %}
  {% if raw_post_hooks_on_pass is string %}
      {% do post_hooks_on_pass_ns.value.append(fromjson(make_hook_config(raw_post_hooks_on_pass, true))) %}
  {% elif raw_post_hooks_on_pass is mapping %}
      {% do post_hooks_on_pass_ns.value.append({'sql': raw_post_hooks_on_pass.get('sql'), 'transaction': raw_post_hooks_on_pass.get('transaction', true)}) %}
  {% elif raw_post_hooks_on_pass is iterable %}
      {% for hook in raw_post_hooks_on_pass %}
          {% if hook is string %}
              {% do post_hooks_on_pass_ns.value.append(fromjson(make_hook_config(hook, true))) %}
          {% elif hook is mapping %}
              {% do post_hooks_on_pass_ns.value.append({'sql': hook.get('sql'), 'transaction': hook.get('transaction', true)}) %}
          {% endif %}
      {% endfor %}
  {% endif %}

  {% set post_hooks_on_fail_ns = namespace(value=[]) %}
  {% if raw_post_hooks_on_fail is string %}
      {% do post_hooks_on_fail_ns.value.append(fromjson(make_hook_config(raw_post_hooks_on_fail, true))) %}
  {% elif raw_post_hooks_on_fail is mapping %}
      {% do post_hooks_on_fail_ns.value.append({'sql': raw_post_hooks_on_fail.get('sql'), 'transaction': raw_post_hooks_on_fail.get('transaction', true)}) %}
  {% elif raw_post_hooks_on_fail is iterable %}
      {% for hook in raw_post_hooks_on_fail %}
          {% if hook is string %}
              {% do post_hooks_on_fail_ns.value.append(fromjson(make_hook_config(hook, true))) %}
          {% elif hook is mapping %}
              {% do post_hooks_on_fail_ns.value.append({'sql': hook.get('sql'), 'transaction': hook.get('transaction', true)}) %}
          {% endif %}
      {% endfor %}
  {% endif %}

  {% set sql_with_limit %}
    {{ get_limit_subquery_sql(sql, limit) }}
  {% endset %}

  {{ run_hooks(pre_hooks, inside_transaction=False) }}
  {{ run_hooks(pre_hooks, inside_transaction=True) }}

  {% if should_store_failures() %}

    {% set identifier = model['alias'] %}
    {% set old_relation = adapter.get_relation(database=database, schema=schema, identifier=identifier) %}

    {% set store_failures_as = config.get('store_failures_as') %}
    {% if store_failures_as == none %}{% set store_failures_as = 'table' %}{% endif %}
    {% if store_failures_as not in ['table', 'view'] %}
        {{ exceptions.raise_compiler_error(
            "'" ~ store_failures_as ~ "' is not a valid value for `store_failures_as`. "
            "Accepted values are: ['ephemeral', 'table', 'view']"
        ) }}
    {% endif %}

    {% set target_relation = api.Relation.create(
        identifier=identifier, schema=schema, database=database, type=store_failures_as) -%} %}

    {% if old_relation %}
        {% do adapter.drop_relation(old_relation) %}
    {% endif %}

    {% call statement(auto_begin=True) %}
        {% if sql_header %}{{ sql_header }}{% endif %}
        {{ get_create_sql(target_relation, sql_with_limit) }}
    {% endcall %}

    {% do relations.append(target_relation) %}

    {% set main_sql %}
        select *
        from {{ target_relation }}
    {% endset %}

    {{ adapter.commit() }}

  {% else %}

      {% set main_sql = sql_with_limit %}

  {% endif %}

  {% set fail_calc = config.get('fail_calc') %}
  {% set warn_if = config.get('warn_if') %}
  {% set error_if = config.get('error_if') %}

  {% call statement('main', fetch_result=True) -%}

    {% if sql_header %}{{ sql_header }}{% endif %}
    {{ get_test_sql(main_sql, fail_calc, warn_if, error_if, limit=none)}}

  {%- endcall %}

  {% set post_hooks = post_hooks_always_ns.value %}
  {% set main_result = load_result('main') %}
  {% set row = main_result['table'].rows[0] if main_result and main_result['table'] and (main_result['table'].rows | length) > 0 else none %}
  {% set test_status = 'pass' if row and (row['failures'] | int) == 0 and not row['should_warn'] and not row['should_error'] else 'fail' %}
  {% if test_status == 'pass' %}
      {% set post_hooks = post_hooks + post_hooks_on_pass_ns.value %}
  {% else %}
      {% set post_hooks = post_hooks + post_hooks_on_fail_ns.value %}
  {% endif %}

  {{ run_hooks(post_hooks, inside_transaction=True) }}
  {{ adapter.commit() }}
  {{ run_hooks(post_hooks, inside_transaction=False) }}

  {{ return({'relations': relations}) }}

{%- endmaterialization -%}


{%- materialization test, adapter='snowflake' -%}

    {% set original_query_tag = set_query_tag() %}
    {% set relations = materialization_test_default() %}
    {% do unset_query_tag(original_query_tag) %}
    {{ return(relations) }}

{%- endmaterialization -%}
