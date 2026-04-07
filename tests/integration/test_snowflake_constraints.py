from __future__ import annotations

import os

import snowflake.connector


def test_snowflake_constraint_hooks(snowflake_dbt_runner):
    snowflake_dbt_runner(["deps"])
    snowflake_dbt_runner(["seed"])
    snowflake_dbt_runner(["run"])
    snowflake_dbt_runner(["test", "--select", "constraint_primary_key"], expect_pass=True)
    snowflake_dbt_runner(["test", "--select", "constraint_unique_not_null"], expect_pass=True)
    snowflake_dbt_runner(["test", "--select", "constraint_not_null"], expect_pass=True)
    snowflake_dbt_runner(["test", "--select", "constraint_fail_norely"], expect_pass=False)

    connection = snowflake.connector.connect(
        account=os.environ["SNOWFLAKE_ACCOUNT"],
        user=os.environ["SNOWFLAKE_USER"],
        password=os.environ["SNOWFLAKE_PASSWORD"],
        database=os.environ["SNOWFLAKE_DATABASE"],
        warehouse=os.environ["SNOWFLAKE_WAREHOUSE"],
        schema=os.environ["SNOWFLAKE_SCHEMA"],
    )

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

    connection = snowflake.connector.connect(
        account=os.environ["SNOWFLAKE_ACCOUNT"],
        user=os.environ["SNOWFLAKE_USER"],
        password=os.environ["SNOWFLAKE_PASSWORD"],
        database=os.environ["SNOWFLAKE_DATABASE"],
        warehouse=os.environ["SNOWFLAKE_WAREHOUSE"],
        schema=os.environ["SNOWFLAKE_SCHEMA"],
    )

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
