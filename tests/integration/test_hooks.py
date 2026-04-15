from __future__ import annotations

import duckdb


def _fetch_events(database_path):
    with duckdb.connect(str(database_path)) as con:
        return [row[0] for row in con.execute("select event from audit_log order by rowid").fetchall()]


def test_singular_hooks(dbt_runner, profiles_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["run-operation", "create_audit_log"])
    dbt_runner(["run-operation", "clear_audit_log"])
    dbt_runner(["test", "--select", "hook_pass"], expect_pass=True)

    events = _fetch_events(profiles_dir / "integration.duckdb")
    assert events == [
        "singular_pre_outside",
        "singular_pre",
        "singular_always",
        "singular_pass",
        "singular_always_outside",
    ]

    dbt_runner(["run-operation", "clear_audit_log"])
    dbt_runner(["test", "--select", "hook_fail"], expect_pass=False)
    events = _fetch_events(profiles_dir / "integration.duckdb")
    assert events == [
        "singular_fail_always",
        "singular_fail",
        "singular_fail_outside",
    ]


def test_warning_routes_only_always_hooks(dbt_runner, profiles_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["run-operation", "create_audit_log"])
    dbt_runner(["run-operation", "clear_audit_log"])
    result = dbt_runner(["test", "--select", "hook_warn"], expect_pass=True)

    events = _fetch_events(profiles_dir / "integration.duckdb")
    assert "WARN" in result.stdout
    assert events == ["singular_warn_always"]


def test_generic_hooks(dbt_runner, profiles_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["run-operation", "create_audit_log"])
    dbt_runner(["run-operation", "clear_audit_log"])
    dbt_runner(["test", "--select", "stg_orders", "stg_customers", "--exclude", "test_type:singular"], expect_pass=False)

    events = _fetch_events(profiles_dir / "integration.duckdb")
    assert "generic_pre" in events
    assert "generic_always" in events
    assert "generic_pass" in events
    assert "generic_fail" in events


def test_singular_hook_column_inference_failure_is_explicit(dbt_runner):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    result = dbt_runner(["test", "--select", "singular_inference_ambiguous"], expect_pass=False)

    assert "Could not resolve columns for create_not_null" in result.stdout


def test_singular_hook_multi_relation_inference_failure_is_explicit(dbt_runner):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    result = dbt_runner(["test", "--select", "singular_inference_multi_ref"], expect_pass=False)

    assert "because the test references multiple relations" in result.stdout


def test_invalid_hook_payload_fails_fast(dbt_runner):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    result = dbt_runner(["test", "--select", "hook_invalid_payload"], expect_pass=False)

    assert "hook dict requires a non-empty string `sql` value" in result.stdout
