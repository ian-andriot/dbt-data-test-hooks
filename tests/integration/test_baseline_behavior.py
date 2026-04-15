from __future__ import annotations

import json

import duckdb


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
