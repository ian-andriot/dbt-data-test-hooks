from __future__ import annotations

import duckdb


def _fetch_events(database_path):
    with duckdb.connect(str(database_path)) as con:
        return [row[0] for row in con.execute("select event from audit_log order by event").fetchall()]


def test_singular_hooks(dbt_runner, profiles_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["run-operation", "create_audit_log"])
    dbt_runner(["run-operation", "clear_audit_log"])
    dbt_runner(["test", "--select", "hook_pass"], expect_pass=True)
    dbt_runner(["test", "--select", "hook_fail"], expect_pass=False)

    events = _fetch_events(profiles_dir / "integration.duckdb")
    assert "singular_pre" in events
    assert "singular_pre_outside" in events
    assert "singular_always" in events
    assert "singular_pass" in events
    assert "singular_fail_always" in events
    assert "singular_fail" in events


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
