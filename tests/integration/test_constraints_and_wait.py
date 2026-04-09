from __future__ import annotations

import duckdb


def test_wait_hook_accepts_existing_audit_relation(dbt_runner):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["test", "--select", "wait_target"], expect_pass=False)
    result = dbt_runner(["test", "--select", "wait_consumer"], expect_pass=True)
    assert "PASS" in result.stdout


def test_duckdb_constraint_hooks(dbt_runner, profiles_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["test", "--select", "constraint_primary_key"], expect_pass=True)
    dbt_runner(["test", "--select", "constraint_unique_not_null"], expect_pass=True)
    dbt_runner(["test", "--select", "constraint_not_null"], expect_pass=True)
    dbt_runner(["test", "--select", "tag:inference_model_level"], expect_pass=True)
    dbt_runner(["test", "--select", "tag:inference_source"], expect_pass=True)

    with duckdb.connect(str(profiles_dir / "integration.duckdb")) as con:
        order_constraints = con.execute(
            """
            select constraint_type
            from information_schema.table_constraints
            where table_name = 'stg_orders'
            """
        ).fetchall()
        inference_constraints = con.execute(
            """
            select constraint_type
            from information_schema.table_constraints
            where table_name = 'stg_inference_target'
            """
        ).fetchall()
        indexes = con.execute(
            """
            select index_name, is_unique
            from duckdb_indexes()
            where table_name = 'stg_customers'
            """
        ).fetchall()
        columns = con.execute(
            """
            select column_name, is_nullable
            from information_schema.columns
            where table_name = 'stg_orders'
            order by column_name
            """
        ).fetchall()
        source_columns = con.execute(
            """
            select column_name, is_nullable
            from information_schema.columns
            where table_name = 'orders'
            order by column_name
            """
        ).fetchall()

    assert any(row[0] == "PRIMARY KEY" for row in order_constraints)
    assert any(row[0] == "PRIMARY KEY" for row in inference_constraints)
    assert any(name.endswith("_email_uk") and is_unique for name, is_unique in indexes)
    assert ("status", "NO") in columns
    assert ("status", "NO") in source_columns
