{% materialization test, default %}
  {{ return(data_test_hooks.materialization_test_default()) }}
{% endmaterialization %}


{% materialization test, adapter='snowflake' %}
  {{ return(data_test_hooks.materialization_test_snowflake()) }}
{% endmaterialization %}
