{% macro primary_key(columns=none, relation=none, constraint_name=none, rely=none) %}
    {{ return(adapter.dispatch('create_primary_key', 'data_test_hooks')(columns, relation, constraint_name, rely)) }}
{% endmacro %}


{% macro create_unique(columns=none, relation=none, constraint_name=none, rely=none) %}
    {{ return(adapter.dispatch('create_unique', 'data_test_hooks')(columns, relation, constraint_name, rely)) }}
{% endmacro %}


{% macro create_not_null(columns=none, relation=none) %}
    {{ return(adapter.dispatch('create_not_null', 'data_test_hooks')(columns, relation)) }}
{% endmacro %}


{% macro create_check(expression=none, relation=none, constraint_name=none, columns=none, values=none) %}
    {{ return(adapter.dispatch('create_check', 'data_test_hooks')(expression, relation, constraint_name, columns, values)) }}
{% endmacro %}


{% macro foreign_key(columns=none, pk_relation=none, pk_columns=none, fk_relation=none, constraint_name=none, rely=none) %}
    {{ return(adapter.dispatch('create_foreign_key', 'data_test_hooks')(columns, pk_relation, pk_columns, fk_relation, constraint_name, rely)) }}
{% endmacro %}


{% macro backup_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {{ return(adapter.dispatch('backup_relation', 'data_test_hooks')(relation, backup_relation, backup_suffix, transient)) }}
{% endmacro %}


{% macro restore_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {{ return(adapter.dispatch('restore_relation', 'data_test_hooks')(relation, backup_relation, backup_suffix, transient)) }}
{% endmacro %}


{% macro drop_backup_relation(relation=none, backup_relation=none, backup_suffix=none) %}
    {{ return(adapter.dispatch('drop_backup_relation', 'data_test_hooks')(relation, backup_relation, backup_suffix)) }}
{% endmacro %}


{% macro restore_relation_from_time_travel(relation=none, timestamp=none, ignore_missing_relation=false) %}
    {{ return(adapter.dispatch('restore_relation_from_time_travel', 'data_test_hooks')(relation, timestamp, ignore_missing_relation)) }}
{% endmacro %}
