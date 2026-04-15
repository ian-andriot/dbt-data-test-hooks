from __future__ import annotations

import duckdb


def test_duckdb_constraint_hooks(dbt_runner, profiles_dir):
    dbt_runner(["deps"])
    dbt_runner(["seed"])
    dbt_runner(["run"])
    dbt_runner(["test", "--select", "constraint_primary_key"], expect_pass=True)
    dbt_runner(["test", "--select", "constraint_multi_column_primary_key"], expect_pass=True)
    dbt_runner(["test", "--select", "constraint_unique_not_null"], expect_pass=True)
    dbt_runner(["test", "--select", "constraint_not_null"], expect_pass=True)
    dbt_runner(["test", "--select", "tag:constraint_check"], expect_pass=True)
    dbt_runner(["test", "--select", "tag:inference_model_level"], expect_pass=True)
    dbt_runner(["test", "--select", "tag:inference_column_helpers", "--threads", "1"], expect_pass=True)
    dbt_runner(["test", "--select", "singular_inference_single_ref"], expect_pass=True)
    dbt_runner(["test", "--select", "tag:inference_source"], expect_pass=True)
    dbt_runner(
        [
            "test",
            "--select",
            "constraint_primary_key",
            "constraint_multi_column_primary_key",
            "constraint_unique_not_null",
            "constraint_not_null",
            "tag:inference_column_helpers",
            "--threads",
            "1",
        ],
        expect_pass=True,
    )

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
        multi_column_pk_constraints = con.execute(
            """
            select constraint_type
            from information_schema.table_constraints
            where table_name = 'stg_multi_column_pk_target'
            """
        ).fetchall()
        multi_column_pk_columns = con.execute(
            """
            select column_name
            from information_schema.key_column_usage
            where table_name = 'stg_multi_column_pk_target'
            order by ordinal_position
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
        column_inference_constraints = con.execute(
            """
            select constraint_type
            from information_schema.table_constraints
            where table_name = 'stg_column_inference_target'
            """
        ).fetchall()
        column_inference_columns = con.execute(
            """
            select column_name, is_nullable
            from information_schema.columns
            where table_name = 'stg_column_inference_target'
            order by column_name
            """
        ).fetchall()
        singular_inference_constraints = con.execute(
            """
            select constraint_type
            from information_schema.table_constraints
            where table_name = 'stg_singular_inference_target'
            """
        ).fetchall()

    assert any(row[0] == "PRIMARY KEY" for row in order_constraints)
    assert any(row[0] == "PRIMARY KEY" for row in inference_constraints)
    assert any(row[0] == "PRIMARY KEY" for row in multi_column_pk_constraints)
    assert multi_column_pk_columns == [("order_id",), ("customer_id",)]
    assert any(name.endswith("_email_uk") and is_unique for name, is_unique in indexes)
    assert ("status", "NO") in columns
    assert ("status", "NO") in source_columns
    assert any(row[0] == "PRIMARY KEY" for row in column_inference_constraints)
    assert ("status", "NO") in column_inference_columns
    assert any(row[0] == "PRIMARY KEY" for row in singular_inference_constraints)


def test_duckdb_model_post_hook_check_helper(dbt_runner):
    dbt_runner(["deps"])
    dbt_runner(["run", "--select", "check_post_hook_target"])
