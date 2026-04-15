{% macro default__create_primary_key(columns, relation=none, constraint_name=none, rely=none) %}
    {{ exceptions.raise_compiler_error("create_primary_key is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__create_unique(columns, relation=none, constraint_name=none, rely=none) %}
    {{ exceptions.raise_compiler_error("create_unique is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__create_not_null(columns, relation=none) %}
    {{ exceptions.raise_compiler_error("create_not_null is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__create_check(expression=none, relation=none, constraint_name=none, columns=none, values=none) %}
    {{ exceptions.raise_compiler_error("create_check is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__create_foreign_key(columns, pk_relation, pk_columns, fk_relation=none, constraint_name=none, rely=none) %}
    {{ exceptions.raise_compiler_error("create_foreign_key is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__backup_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {{ exceptions.raise_compiler_error("backup_relation is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__restore_relation(relation=none, backup_relation=none, backup_suffix=none, transient=none) %}
    {{ exceptions.raise_compiler_error("restore_relation is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__drop_backup_relation(relation=none, backup_relation=none, backup_suffix=none) %}
    {{ exceptions.raise_compiler_error("drop_backup_relation is not implemented for adapter " ~ target.type) }}
{% endmacro %}


{% macro default__restore_relation_from_time_travel(relation=none, timestamp=none, ignore_missing_relation=false) %}
    {{ exceptions.raise_compiler_error("restore_relation_from_time_travel is not implemented for adapter " ~ target.type) }}
{% endmacro %}
