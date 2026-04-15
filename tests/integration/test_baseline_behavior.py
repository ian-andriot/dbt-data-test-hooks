from __future__ import annotations

import json
from pathlib import Path

import duckdb


ROOT = Path(__file__).resolve().parents[2]


def _single_run_result(project_dir):
    results_path = project_dir / "target" / "run_results.json"
    payload = json.loads(results_path.read_text(encoding="utf-8"))
    assert len(payload["results"]) == 1
    result = payload["results"][0]
    assert {"status", "failures", "adapter_response", "unique_id"}.issubset(result)
    assert result["unique_id"].startswith("test.")
    return result


def test_default_singular_and_generic_tests_run(dbt_runner):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["run-operation", "create_audit_log"])
    dbt_runner(["run-operation", "clear_audit_log"])

    passing = dbt_runner(["test", "--select", "hook_pass"], expect_pass=True)
    failing = dbt_runner(["test", "--select", "failing_orders"], expect_pass=False)
    generic = dbt_runner(["test", "--select", "stg_orders", "stg_customers"], expect_pass=False)

    assert "PASS" in passing.stdout
    assert "FAIL" in failing.stdout
    assert "FAIL" in generic.stdout


def test_passing_test_result_shape_matches_dbt_contract(dbt_runner, project_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["run-operation", "create_audit_log"])
    dbt_runner(["test", "--select", "hook_pass"], expect_pass=True)

    result = _single_run_result(project_dir)
    assert result["status"] == "pass"
    assert result["failures"] == 0


def test_failing_test_result_shape_matches_dbt_contract(dbt_runner, project_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["test", "--select", "failing_orders"], expect_pass=False)

    result = _single_run_result(project_dir)
    assert result["status"] == "fail"
    assert result["failures"] > 0


def test_store_failures_still_works(dbt_runner, profiles_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["test", "--select", "store_failures"], expect_pass=False)

    with duckdb.connect(str(profiles_dir / "integration.duckdb")) as con:
        relation_count = con.execute(
            """
            select count(*)
            from information_schema.tables
            where table_name = 'store_failures'
            """
        ).fetchone()[0]

    assert relation_count == 1


def test_store_failures_as_view_still_works(dbt_runner, profiles_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["test", "--select", "store_failures_view"], expect_pass=False)

    with duckdb.connect(str(profiles_dir / "integration.duckdb")) as con:
        relation_type = con.execute(
            """
            select table_type
            from information_schema.tables
            where table_name = 'store_failures_view'
            """
        ).fetchone()[0]

    assert relation_type == "VIEW"


def test_store_failures_and_post_hooks_can_run_together(dbt_runner, profiles_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["run-operation", "create_audit_log"])
    dbt_runner(["run-operation", "clear_audit_log"])
    dbt_runner(["test", "--select", "store_failures_with_hook"], expect_pass=False)

    with duckdb.connect(str(profiles_dir / "integration.duckdb")) as con:
        relation_count = con.execute(
            """
            select count(*)
            from information_schema.tables
            where table_name = 'store_failures_with_hook'
            """
        ).fetchone()[0]
        events = [row[0] for row in con.execute("select event from audit_log order by rowid").fetchall()]

    assert relation_count == 1
    assert events == ["store_failures_always"]


def test_limit_config_still_limits_test_failures(dbt_runner, project_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["test", "--select", "baseline_limit"], expect_pass=False)

    result = _single_run_result(project_dir)
    assert result["status"] == "fail"
    assert result["failures"] == 1


def test_fail_calc_warn_if_and_error_if_still_shape_test_status(dbt_runner, project_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])

    dbt_runner(["test", "--select", "baseline_warn_if"], expect_pass=True)
    warning_result = _single_run_result(project_dir)
    assert warning_result["status"] == "warn"
    assert warning_result["failures"] == 2

    dbt_runner(["test", "--select", "baseline_error_if_allows_failures"], expect_pass=True)
    passing_result = _single_run_result(project_dir)
    assert passing_result["status"] == "pass"
    assert passing_result["failures"] == 0

    dbt_runner(["test", "--select", "baseline_fail_calc_error"], expect_pass=False)
    failing_result = _single_run_result(project_dir)
    assert failing_result["status"] == "fail"
    assert failing_result["failures"] == 600


def test_materialization_preserves_sql_header_and_relations_contract():
    materialization_sql = (ROOT / "macros/materializations/tests/test.sql").read_text(encoding="utf-8")

    assert "config.get('sql_header') if flags.REQUIRE_SQL_HEADER_IN_TEST_CONFIGS else none" in materialization_sql
    assert materialization_sql.count("{% if sql_header %}{{ sql_header }}{% endif %}") == 2
    assert "{{ return({'relations': relations}) }}" in materialization_sql


def test_composite_generic_test(dbt_runner):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run", "--select", "stg_customers", "composite_target", "composite_failure_target"])

    model_passing = dbt_runner(["test", "--select", "tag:composite_model_pass"], expect_pass=True)
    column_passing = dbt_runner(["test", "--select", "tag:composite_column_pass"], expect_pass=True)
    column_relationship_passing = dbt_runner(["test", "--select", "tag:composite_column_relationship_pass"], expect_pass=True)
    model_failing = dbt_runner(["test", "--select", "tag:composite_model_fail"], expect_pass=False)
    column_failing = dbt_runner(["test", "--select", "tag:composite_column_fail"], expect_pass=False)
    column_relationship_failing = dbt_runner(["test", "--select", "tag:composite_column_relationship_fail"], expect_pass=False)

    assert "PASS" in model_passing.stdout
    assert "PASS" in column_passing.stdout
    assert "PASS" in column_relationship_passing.stdout
    assert "FAIL" in model_failing.stdout
    assert "FAIL" in column_failing.stdout
    assert "FAIL" in column_relationship_failing.stdout
