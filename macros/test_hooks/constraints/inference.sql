{% macro resolve_backup_target_relation(relation) %}
    {% if relation is not none %}
        {{ return(relation) }}
    {% endif %}

    {% if model is defined and model and model.resource_type == 'test' %}
        {% set candidates = data_test_hooks.relation_candidates_from_test_node(model) %}
        {% if (candidates | length) == 1 %}
            {{ return(candidates[0]) }}
        {% elif (candidates | length) > 1 %}
            {{ exceptions.raise_compiler_error("Could not resolve a target relation for backup/restore because the current test references multiple relations. Pass `relation=` explicitly.") }}
        {% endif %}
    {% endif %}

    {% if this is defined and this %}
        {{ return(this) }}
    {% endif %}

    {% if model is defined and model %}
        {% set candidates = data_test_hooks.relation_candidates_from_test_node(model) %}
        {% if (candidates | length) == 1 %}
            {{ return(candidates[0]) }}
        {% elif (candidates | length) > 1 %}
            {{ exceptions.raise_compiler_error("Could not resolve a target relation for backup/restore because the current test references multiple relations. Pass `relation=` explicitly.") }}
        {% endif %}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve a target relation for backup/restore. Pass `relation=` explicitly or call the helper from model context where `this` is available.") }}
{% endmacro %}


{% macro resolve_graph_target_relation(relation=none, target_name='target relation') %}
    {% if relation is not none %}
        {{ return(relation) }}
    {% endif %}

    {% set candidates = data_test_hooks.relation_candidates_from_test_node(model) %}
    {% if (candidates | length) == 1 %}
        {{ return(candidates[0]) }}
    {% elif (candidates | length) > 1 %}
        {{ exceptions.raise_compiler_error("Could not resolve a " ~ target_name ~ " because the test references multiple relations. Pass `relation=` explicitly.") }}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve a " ~ target_name ~ ". Pass `relation=` explicitly.") }}
{% endmacro %}


{% macro relation_candidates_from_test_node(test_node) %}
    {% set candidates = [] %}

    {# Generic and source tests carry the tested node as `attached_node`. #}
    {% if test_node.get('attached_node') %}
        {{ return(data_test_hooks.dedupe_relations(data_test_hooks.relation_candidates_from_node_ids([test_node['attached_node']]))) }}
    {% endif %}

    {% if test_node.get('depends_on') and test_node['depends_on'].get('nodes') %}
        {% set candidates = data_test_hooks.relation_candidates_from_node_ids(test_node['depends_on']['nodes']) %}
    {% endif %}

    {# Singular tests can expose parsed refs/sources without useful dependency nodes. #}
    {% if (candidates | length) == 0 and test_node.get('refs') %}
        {% set candidates = candidates + data_test_hooks.relation_candidates_from_refs(test_node['refs']) %}
    {% endif %}

    {% if (candidates | length) == 0 and test_node.get('sources') %}
        {% set candidates = candidates + data_test_hooks.relation_candidates_from_sources(test_node['sources']) %}
    {% endif %}

    {{ return(data_test_hooks.dedupe_relations(candidates)) }}
{% endmacro %}


{% macro relation_candidates_from_node_ids(node_ids) %}
    {% set candidates = [] %}
    {% for node_id in node_ids %}
        {% if graph.nodes.get(node_id) %}
            {% set node = graph.nodes[node_id] %}
            {% if node.resource_type != 'test' %}
                {% do candidates.append(data_test_hooks.relation_from_node(node)) %}
            {% endif %}
        {% elif graph.sources.get(node_id) %}
            {% do candidates.append(data_test_hooks.relation_from_node(graph.sources[node_id])) %}
        {% endif %}
    {% endfor %}
    {{ return(candidates) }}
{% endmacro %}


{% macro relation_candidates_from_refs(refs) %}
    {% set candidates = [] %}
    {% for ref_reference in refs %}
        {% do candidates.append(data_test_hooks.relation_from_ref_reference(ref_reference)) %}
    {% endfor %}
    {{ return(candidates) }}
{% endmacro %}


{% macro relation_candidates_from_sources(sources) %}
    {% set candidates = [] %}
    {% for source_reference in sources %}
        {% do candidates.append(source(source_reference[0], source_reference[1])) %}
    {% endfor %}
    {{ return(candidates) }}
{% endmacro %}


{% macro relation_from_node(node) %}
    {% set relation_type = data_test_hooks.relation_type_from_node(node) %}
    {{ return(api.Relation.create(
        database=node.database,
        schema=node.schema,
        identifier=node.alias or node.identifier or node.name,
        type=relation_type
    )) }}
{% endmacro %}


{% macro relation_type_from_node(node) %}
    {% if node.resource_type == 'model' %}
        {% set materialized = node.config.get('materialized') if node.config is mapping else none %}
        {% if materialized in ['table', 'incremental'] %}
            {{ return('table') }}
        {% elif materialized == 'view' %}
            {{ return('view') }}
        {% elif materialized == 'dynamic_table' %}
            {{ return('dynamic_table') }}
        {% endif %}
    {% elif node.resource_type == 'seed' %}
        {{ return('table') }}
    {% endif %}
    {{ return(none) }}
{% endmacro %}


{% macro relation_from_ref_reference(ref_reference) %}
    {% if ref_reference is mapping %}
        {% set ref_name = ref_reference.get('name') %}
        {% set ref_package = ref_reference.get('package') %}
        {% set ref_version = ref_reference.get('version') %}
    {% else %}
        {% set ref_name = ref_reference[-1] %}
        {% set ref_package = ref_reference[0] if (ref_reference | length) > 1 else none %}
        {% set ref_version = none %}
    {% endif %}

    {% if ref_package and ref_version %}
        {{ return(ref(ref_package, ref_name, v=ref_version)) }}
    {% elif ref_package %}
        {{ return(ref(ref_package, ref_name)) }}
    {% elif ref_version %}
        {{ return(ref(ref_name, v=ref_version)) }}
    {% endif %}
    {{ return(ref(ref_name)) }}
{% endmacro %}


{% macro dedupe_relations(relations) %}
    {% set seen = [] %}
    {% set deduped = [] %}
    {% for relation in relations %}
        {% set relation_key = relation | string %}
        {% if relation_key not in seen %}
            {% do seen.append(relation_key) %}
            {% do deduped.append(relation) %}
        {% endif %}
    {% endfor %}
    {{ return(deduped) }}
{% endmacro %}


{% macro resolve_constraint_columns(columns=none, macro_name='constraint helper') %}
    {% if columns is string %}
        {{ return([columns]) }}
    {% endif %}

    {% if columns is not none %}
        {{ return(columns) }}
    {% endif %}

    {% if column_name is defined and column_name %}
        {{ return([column_name]) }}
    {% endif %}

    {% if model.get('column_name') %}
        {{ return([model['column_name']]) }}
    {% endif %}

    {# Generic tests can store their column argument in test metadata instead of context. #}
    {% if model.get('test_metadata') and model['test_metadata'].get('kwargs') and model['test_metadata']['kwargs'].get('column_name') %}
        {{ return([model['test_metadata']['kwargs']['column_name']]) }}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve columns for " ~ macro_name ~ ". Pass `columns=` explicitly.") }}
{% endmacro %}


{% macro resolve_accepted_values(values=none, macro_name='constraint helper') %}
    {% if values is not none %}
        {{ return(values) }}
    {% endif %}

    {# accepted_values exposes `values` through test metadata when called from a hook. #}
    {% if model.get('test_metadata') and model['test_metadata'].get('kwargs') and model['test_metadata']['kwargs'].get('values') is not none %}
        {{ return(model['test_metadata']['kwargs']['values']) }}
    {% endif %}

    {{ exceptions.raise_compiler_error("Could not resolve accepted values for " ~ macro_name ~ ". Pass `values=` explicitly or call the helper from an accepted_values test.") }}
{% endmacro %}


{% macro constraint_column_csv(columns) %}
    {% set quoted_columns = [] %}
    {% for column in columns %}
        {% do quoted_columns.append(adapter.quote_as_configured(column, 'identifier')) %}
    {% endfor %}
    {{ return(quoted_columns | join(', ')) }}
{% endmacro %}


{% macro default_constraint_name(relation, columns, suffix, fallback='constraint') %}
    {% set name_component = (columns | join('_')) if (columns | length) > 0 else fallback %}
    {{ return((relation.identifier ~ "_" ~ name_component ~ "_" ~ suffix) | upper) }}
{% endmacro %}


{% macro check_literal(value) %}
    {{ return(adapter.dispatch('check_literal', 'data_test_hooks')(value)) }}
{% endmacro %}


{% macro sql_string_literal(value) %}
    {{ return("'" ~ (value | string | replace("'", "''")) ~ "'") }}
{% endmacro %}


{% macro default__check_literal(value) %}
    {% if value is none %}
        {{ return('null') }}
    {% elif value is boolean %}
        {{ return('true' if value else 'false') }}
    {% elif value is number %}
        {{ return(value | string) }}
    {% else %}
        {{ return("'" ~ (value | string | replace("'", "''")) ~ "'") }}
    {% endif %}
{% endmacro %}


{% macro resolve_check_expression(expression=none, columns=none, values=none, macro_name='create_check') %}
    {% if expression is not none %}
        {# Raw expressions are caller-owned SQL; only inferred accepted_values checks are built here. #}
        {{ return(expression) }}
    {% endif %}

    {% set resolved_columns = data_test_hooks.resolve_constraint_columns(columns, macro_name) %}
    {% if resolved_columns | length != 1 %}
        {{ exceptions.raise_compiler_error(macro_name ~ " can infer an accepted_values check expression for one column only. Pass `expression=` explicitly for multi-column checks.") }}
    {% endif %}

    {% set resolved_values = data_test_hooks.resolve_accepted_values(values, macro_name) %}
    {% if resolved_values | length == 0 %}
        {{ exceptions.raise_compiler_error(macro_name ~ " requires at least one accepted value when inferring a CHECK expression.") }}
    {% endif %}
    {% set sql_values = [] %}
    {% for value in resolved_values %}
        {% do sql_values.append(data_test_hooks.check_literal(value)) %}
    {% endfor %}

    {{ return(adapter.quote_as_configured(resolved_columns[0], 'identifier') ~ " in (" ~ (sql_values | join(', ')) ~ ")") }}
{% endmacro %}


{% macro resolve_backup_relation(target_relation, backup_relation=none, backup_suffix=none) %}
    {% if backup_relation is not none %}
        {{ return(backup_relation) }}
    {% endif %}

    {% set backup_relation_type = target_relation.type or 'table' %}
    {% if backup_suffix is not none %}
        {{ return(make_backup_relation(target_relation, backup_relation_type, backup_suffix)) }}
    {% endif %}
    {{ return(make_backup_relation(target_relation, backup_relation_type)) }}
{% endmacro %}
