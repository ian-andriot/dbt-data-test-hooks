from __future__ import annotations

import duckdb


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
