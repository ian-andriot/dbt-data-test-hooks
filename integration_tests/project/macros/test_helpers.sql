{% macro create_audit_log() %}
    {% do run_query("create table if not exists audit_log (event varchar, node_name varchar)") %}
{% endmacro %}

{% macro clear_audit_log() %}
    {% do run_query("delete from audit_log") %}
{% endmacro %}

{% macro insert_audit_log(event_name) %}
    {% do run_query("insert into audit_log(event, node_name) values ('" ~ event_name ~ "', '" ~ model.name ~ "')") %}
{% endmacro %}
