{% materialization test, default %}
  {{ return(dbt_data_test_hooks.materialization_test_default()) }}
{% endmaterialization %}


{% materialization test, adapter='snowflake' %}
  {{ return(dbt_data_test_hooks.materialization_test_snowflake()) }}
{% endmaterialization %}
