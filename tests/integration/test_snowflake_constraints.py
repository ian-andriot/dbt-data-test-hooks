from __future__ import annotations

import os

import snowflake.connector


def _snowflake_connection():
    return snowflake.connector.connect(
        account=os.environ["SNOWFLAKE_ACCOUNT"],
        user=os.environ["SNOWFLAKE_USER"],
        password=os.environ["SNOWFLAKE_PASSWORD"],
        database=os.environ["SNOWFLAKE_DATABASE"],
        warehouse=os.environ["SNOWFLAKE_WAREHOUSE"],
        schema=os.environ["SNOWFLAKE_SCHEMA"],
    )


def test_snowflake_constraint_hooks(snowflake_dbt_runner):
    snowflake_dbt_runner(["deps"])
    snowflake_dbt_runner(["seed"])
    snowflake_dbt_runner(["run"])
    snowflake_dbt_runner(["test", "--select", "constraint_primary_key"], expect_pass=True)
    snowflake_dbt_runner(["test", "--select", "constraint_unique_not_null"], expect_pass=True)
    snowflake_dbt_runner(["test", "--select", "constraint_not_null"], expect_pass=True)
    snowflake_dbt_runner(["test", "--select", "constraint_fail_norely"], expect_pass=False)

    connection = _snowflake_connection()

    try:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select constraint_type, constraint_name, rely
                from information_schema.table_constraints
                where table_schema = upper(%s)
                  and table_name = 'STG_CUSTOMERS'
                """,
                (os.environ["SNOWFLAKE_SCHEMA"],),
            )
            customer_constraints = cursor.fetchall()

        assert any(row[1] == "STG_CUSTOMERS_CUSTOMER_ID_FAIL_UK" and row[2] != "YES" for row in customer_constraints)
    finally:
        connection.close()

    snowflake_dbt_runner(["test", "--select", "constraint_foreign_key"], expect_pass=True)

    connection = _snowflake_connection()

    try:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select constraint_type, constraint_name, rely
                from information_schema.table_constraints
                where table_schema = upper(%s)
                  and table_name = 'STG_ORDERS'
                """,
                (os.environ["SNOWFLAKE_SCHEMA"],),
            )
            orders_constraints = cursor.fetchall()

            cursor.execute(
                """
                select constraint_type, constraint_name, rely
                from information_schema.table_constraints
                where table_schema = upper(%s)
                  and table_name = 'STG_CUSTOMERS'
                """,
                (os.environ["SNOWFLAKE_SCHEMA"],),
            )
            customer_constraints = cursor.fetchall()

            cursor.execute(
                """
                select column_name, is_nullable
                from information_schema.columns
                where table_schema = upper(%s)
                  and table_name = 'STG_ORDERS'
                order by column_name
                """,
                (os.environ["SNOWFLAKE_SCHEMA"],),
            )
            order_columns = cursor.fetchall()

        assert any(row[0] == "PRIMARY KEY" and row[2] == "YES" for row in orders_constraints)
        assert any(row[0] == "FOREIGN KEY" and row[2] == "YES" for row in orders_constraints)
        assert any(row[0] == "UNIQUE" and row[2] == "YES" for row in customer_constraints)
        assert ("STATUS", "NO") in order_columns
    finally:
        connection.close()


def test_snowflake_backup_and_restore_helpers(snowflake_dbt_runner):
    backup_identifier = "STG_ORDERS_TEST_BACKUP"
    snowflake_dbt_runner(["deps"])
    snowflake_dbt_runner(["seed"])
    snowflake_dbt_runner(["run-operation", "drop_backup_relation_for_test", "--args", f'{{"identifier": "STG_ORDERS", "backup_identifier": "{backup_identifier}"}}'])
    snowflake_dbt_runner(["run"])
    snowflake_dbt_runner(["run-operation", "backup_relation_for_test", "--args", f'{{"identifier": "STG_ORDERS", "backup_identifier": "{backup_identifier}"}}'])

    connection = _snowflake_connection()

    try:
        with connection.cursor() as cursor:
            cursor.execute("delete from STG_ORDERS where ORDER_ID = 4")
            cursor.execute("select count(*) from STG_ORDERS")
            mutated_count = cursor.fetchone()[0]

        assert mutated_count == 3
    finally:
        connection.close()

    snowflake_dbt_runner(["run-operation", "restore_relation_for_test", "--args", f'{{"identifier": "STG_ORDERS", "backup_identifier": "{backup_identifier}"}}'])

    connection = _snowflake_connection()

    try:
        with connection.cursor() as cursor:
            cursor.execute("select count(*) from STG_ORDERS")
            restored_count = cursor.fetchone()[0]
            cursor.execute(
                """
                select count(*)
                from information_schema.tables
                where table_schema = upper(%s)
                  and upper(table_name) = upper(%s)
                """,
                (os.environ["SNOWFLAKE_SCHEMA"], backup_identifier),
            )
            backup_exists = cursor.fetchone()[0]

        assert restored_count == 4
        assert backup_exists == 1
    finally:
        connection.close()

    snowflake_dbt_runner(["run-operation", "drop_backup_relation_for_test", "--args", f'{{"identifier": "STG_ORDERS", "backup_identifier": "{backup_identifier}"}}'])

    connection = _snowflake_connection()

    try:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select count(*)
                from information_schema.tables
                where table_schema = upper(%s)
                  and upper(table_name) = upper(%s)
                """,
                (os.environ["SNOWFLAKE_SCHEMA"], backup_identifier),
            )
            backup_exists = cursor.fetchone()[0]

        assert backup_exists == 0
    finally:
        connection.close()

    snowflake_dbt_runner(["run-operation", "backup_relation_for_test", "--args", f'{{"identifier": "STG_ORDERS", "backup_identifier": "{backup_identifier}"}}'])

    connection = _snowflake_connection()

    try:
        with connection.cursor() as cursor:
            cursor.execute("drop table STG_ORDERS")
    finally:
        connection.close()

    snowflake_dbt_runner(["run-operation", "restore_relation_for_test", "--args", f'{{"identifier": "STG_ORDERS", "backup_identifier": "{backup_identifier}"}}'])

    connection = _snowflake_connection()

    try:
        with connection.cursor() as cursor:
            cursor.execute("select count(*) from STG_ORDERS")
            restored_count = cursor.fetchone()[0]

        assert restored_count == 4
    finally:
        connection.close()

    snowflake_dbt_runner(["run-operation", "drop_backup_relation_for_test", "--args", f'{{"identifier": "STG_ORDERS", "backup_identifier": "{backup_identifier}"}}'])


def test_snowflake_backup_helpers_default_to_this_in_model_context(snowflake_dbt_runner):
    snowflake_dbt_runner(["deps"])
    snowflake_dbt_runner(["seed"])
    snowflake_dbt_runner(["run-operation", "drop_backup_relation_for_test", "--args", '{"identifier": "BACKUP_DEFAULT_TARGET"}'])
    snowflake_dbt_runner(["run", "--vars", '{"enable_backup_default_target": true}', "--select", "backup_default_target"])
    snowflake_dbt_runner(["run", "--vars", '{"enable_backup_default_target": true}', "--select", "backup_default_target"])

    connection = _snowflake_connection()

    try:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select count(*)
                from information_schema.tables
                where table_schema = upper(%s)
                  and upper(table_name) = upper(%s)
                """,
                (os.environ["SNOWFLAKE_SCHEMA"], "BACKUP_DEFAULT_TARGET__backup"),
            )
            backup_exists = cursor.fetchone()[0]

        assert backup_exists == 1
    finally:
        connection.close()

    snowflake_dbt_runner(["run-operation", "drop_backup_relation_for_test", "--args", '{"identifier": "BACKUP_DEFAULT_TARGET"}'])


def test_snowflake_backup_helpers_reject_non_table_relations(snowflake_dbt_runner):
    snowflake_dbt_runner(["deps"])
    snowflake_dbt_runner(["run-operation", "create_view_for_backup_test"])
    result = snowflake_dbt_runner(
        ["run-operation", "backup_relation_for_test", "--args", '{"identifier": "BACKUP_TEST_VIEW"}'],
        expect_pass=False,
    )

    assert "support Snowflake tables only" in result.stdout
