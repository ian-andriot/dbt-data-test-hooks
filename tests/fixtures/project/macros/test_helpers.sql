{% macro create_audit_log() %}
    {% do run_query("create table if not exists audit_log (event varchar, node_name varchar)") %}
{% endmacro %}

{% macro clear_audit_log() %}
    {% do run_query("delete from audit_log") %}
{% endmacro %}

{% macro insert_audit_log_sql(event_name) %}
    {{ return("insert into audit_log(event, node_name) values ('" ~ event_name ~ "', '" ~ model.name ~ "')") }}
{% endmacro %}


{% test has_rows(model) %}
    select *
    from {{ model }}
    where 1 = 0
{% endtest %}


{% test has_no_bad_rows(model) %}
    select *
    from {{ model }}
    where status = 'bad'
{% endtest %}


{% macro backup_relation_for_test(identifier, backup_identifier=none) %}
    {% set relation = adapter.get_relation(database=target.database, schema=target.schema, identifier=identifier) %}
    {% set backup_relation = none %}
    {% if backup_identifier is not none %}
        {% set backup_relation = api.Relation.create(database=target.database, schema=target.schema, identifier=backup_identifier, type='table') %}
    {% endif %}
    {{ return(data_test_hooks.backup_relation(relation=relation, backup_relation=backup_relation, transient=true)) }}
{% endmacro %}


{% macro restore_relation_for_test(identifier, backup_identifier=none) %}
    {% set relation = adapter.get_relation(database=target.database, schema=target.schema, identifier=identifier) %}
    {% if relation is none %}
        {% set relation = api.Relation.create(database=target.database, schema=target.schema, identifier=identifier, type='table') %}
    {% endif %}
    {% set backup_relation = none %}
    {% if backup_identifier is not none %}
        {% set backup_relation = api.Relation.create(database=target.database, schema=target.schema, identifier=backup_identifier, type='table') %}
    {% endif %}
    {{ return(data_test_hooks.restore_relation(relation=relation, backup_relation=backup_relation, transient=true)) }}
{% endmacro %}


{% macro drop_backup_relation_for_test(identifier, backup_identifier=none) %}
    {% set relation = adapter.get_relation(database=target.database, schema=target.schema, identifier=identifier) %}
    {% if relation is none %}
        {% set relation = api.Relation.create(database=target.database, schema=target.schema, identifier=identifier, type='table') %}
    {% endif %}
    {% set backup_relation = none %}
    {% if backup_identifier is not none %}
        {% set backup_relation = api.Relation.create(database=target.database, schema=target.schema, identifier=backup_identifier, type='table') %}
    {% endif %}
    {{ return(data_test_hooks.drop_backup_relation(relation=relation, backup_relation=backup_relation)) }}
{% endmacro %}


{% macro create_view_for_backup_test() %}
    {% do run_query("create or replace view backup_test_view as select 1 as id") %}
{% endmacro %}


{% macro restore_missing_time_travel_relation_for_test(identifier, ignore_missing_relation=false) %}
    {% set relation = api.Relation.create(database=target.database, schema=target.schema, identifier=identifier, type='table') %}
    {{ return(data_test_hooks.restore_relation_from_time_travel(relation=relation, ignore_missing_relation=ignore_missing_relation)) }}
{% endmacro %}


{% macro backup_this_relation_if_exists() %}
    {% if this is defined and adapter.get_relation(database=this.database, schema=this.schema, identifier=this.identifier) is not none %}
        {{ return(data_test_hooks.backup_relation(transient=true)) }}
    {% endif %}
    {{ return('') }}
{% endmacro %}
