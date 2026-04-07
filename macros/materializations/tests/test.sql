{%- materialization test, default -%}

  {% set relations = [] %}
  {% set limit = config.get('limit') %}
  {% set sql_header = config.get('sql_header') if flags.REQUIRE_SQL_HEADER_IN_TEST_CONFIGS else none %}
  {% set meta = dbt_data_test_hooks.dbt_data_test_hooks__test_meta(model) %}
  {% set pre_hooks = dbt_data_test_hooks.dbt_data_test_hooks__normalize_test_hooks(dbt_data_test_hooks.dbt_data_test_hooks__resolve_test_hook(meta, 'test_pre_hook')) %}
  {% set post_hooks_always = dbt_data_test_hooks.dbt_data_test_hooks__normalize_test_hooks(dbt_data_test_hooks.dbt_data_test_hooks__resolve_test_hook(meta, 'test_post_hook')) %}
  {% set post_hooks_on_pass = dbt_data_test_hooks.dbt_data_test_hooks__normalize_test_hooks(dbt_data_test_hooks.dbt_data_test_hooks__resolve_test_hook(meta, 'test_post_hook_on_pass')) %}
  {% set post_hooks_on_fail = dbt_data_test_hooks.dbt_data_test_hooks__normalize_test_hooks(dbt_data_test_hooks.dbt_data_test_hooks__resolve_test_hook(meta, 'test_post_hook_on_fail')) %}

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

  {% set post_hooks = dbt_data_test_hooks.dbt_data_test_hooks__resolved_test_post_hooks(
      post_hooks_always,
      post_hooks_on_pass,
      post_hooks_on_fail,
      load_result('main')
  ) %}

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
