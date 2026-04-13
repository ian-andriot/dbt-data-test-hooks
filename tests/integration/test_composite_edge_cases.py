from __future__ import annotations

from pathlib import Path


def write_composite_edge_case(project_dir: Path, schema_yml: str) -> None:
    models_dir = project_dir / "models"
    (models_dir / "composite_edge_case.sql").write_text(
        "select 1 as id, 10 as amount\n",
        encoding="utf-8",
    )
    (models_dir / "composite_edge_case.yml").write_text(schema_yml, encoding="utf-8")


def test_composite_empty_tests_raise_clear_error(dbt_runner, project_dir):
    write_composite_edge_case(
        project_dir,
        """
version: 2

models:
  - name: composite_edge_case
    data_tests:
      - data_test_hooks.composite:
          config:
            tags: ["composite_empty_tests"]
          arguments:
            tests: []
""",
    )

    dbt_runner(["deps"])
    result = dbt_runner(["test", "--select", "tag:composite_empty_tests"], expect_pass=False)

    assert "Composite `tests` must include at least one child test." in result.stdout


def test_composite_query_missing_sql_raises_clear_error(dbt_runner, project_dir):
    write_composite_edge_case(
        project_dir,
        """
version: 2

models:
  - name: composite_edge_case
    data_tests:
      - data_test_hooks.composite:
          config:
            tags: ["composite_missing_query_sql"]
          arguments:
            tests:
              - query:
                  name: missing_sql
""",
    )

    dbt_runner(["deps"])
    result = dbt_runner(["test", "--select", "tag:composite_missing_query_sql"], expect_pass=False)

    assert "Composite `query` child tests require a non-empty `sql` value." in result.stdout


def test_composite_query_string_shorthand_compiles(dbt_runner, project_dir):
    write_composite_edge_case(
        project_dir,
        """
version: 2

models:
  - name: composite_edge_case
    data_tests:
      - data_test_hooks.composite:
          config:
            tags: ["composite_query_string_shorthand"]
          arguments:
            tests:
              - query: |
                  select *
                  from __model__
                  where id < 0
""",
    )

    dbt_runner(["deps"])
    dbt_runner(["run", "--select", "composite_edge_case"])
    result = dbt_runner(["test", "--select", "tag:composite_query_string_shorthand"])

    assert "PASS" in result.stdout


def test_composite_query_name_controls_emitted_test_name(dbt_runner, project_dir):
    write_composite_edge_case(
        project_dir,
        """
version: 2

models:
  - name: composite_edge_case
    data_tests:
      - data_test_hooks.composite:
          config:
            tags: ["composite_query_name"]
          arguments:
            tests:
              - query:
                  name: custom_query_name
                  sql: |
                    select *
                    from __model__
                    where id < 0
""",
    )

    dbt_runner(["deps"])
    dbt_runner(["run", "--select", "composite_edge_case"])
    dbt_runner(["test", "--select", "tag:composite_query_name"])

    compiled_files = list((project_dir / "target" / "compiled").rglob("*.sql"))
    compiled_sql = "\n".join(path.read_text(encoding="utf-8") for path in compiled_files)

    assert "'custom_query_name' as test_name" in compiled_sql


def test_composite_column_query_uses_outer_column_name(dbt_runner, project_dir):
    write_composite_edge_case(
        project_dir,
        """
version: 2

models:
  - name: composite_edge_case
    columns:
      - name: id
        data_tests:
          - data_test_hooks.composite:
              config:
                tags: ["composite_column_query_outer_column"]
              arguments:
                tests:
                  - query:
                      name: positive_id
                      sql: |
                        select *
                        from __model__
                        where __column_name__ < 0
""",
    )

    dbt_runner(["deps"])
    dbt_runner(["run", "--select", "composite_edge_case"])
    result = dbt_runner(["test", "--select", "tag:composite_column_query_outer_column"])

    assert "PASS" in result.stdout


def test_composite_query_invalid_jinja_is_not_silently_accepted(dbt_runner, project_dir):
    write_composite_edge_case(
        project_dir,
        """
version: 2

models:
  - name: composite_edge_case
    data_tests:
      - data_test_hooks.composite:
          config:
            tags: ["composite_query_invalid_jinja"]
          arguments:
            tests:
              - query:
                  name: invalid_jinja
                  sql: |
                    select *
                    from __model__
                    where id = {{ missing_macro_that_should_not_render() }}
""",
    )

    dbt_runner(["deps"])
    result = dbt_runner(["test", "--select", "tag:composite_query_invalid_jinja"], expect_pass=False)

    assert "missing_macro_that_should_not_render" in result.stdout


def test_composite_unsupported_child_test_raises_clear_error(dbt_runner, project_dir):
    write_composite_edge_case(
        project_dir,
        """
version: 2

models:
  - name: composite_edge_case
    data_tests:
      - data_test_hooks.composite:
          config:
            tags: ["composite_unsupported_child"]
          arguments:
            tests:
              - unsupported_generic_test:
                  arguments:
                    column_name: id
""",
    )

    dbt_runner(["deps"])
    result = dbt_runner(["test", "--select", "tag:composite_unsupported_child"], expect_pass=False)

    assert "Could not find generic test macro `test_unsupported_generic_test`" in result.stdout
    assert "Built-in dbt tests supported by composite are not_null, unique, accepted_values, and relationships" in result.stdout
