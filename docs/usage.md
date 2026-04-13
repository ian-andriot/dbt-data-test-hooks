# Usage

## Hook Config Shape

All package-managed hook configs live under:

```yaml
config:
  meta:
    test_pre_hook: ...
    test_post_hook:
      always: ...
      on_pass: ...
      on_fail: ...
```

Supported keys under `config.meta`:

- `test_pre_hook`
- `test_post_hook`

Each hook key accepts the same shapes as dbt's native model hooks:

- a single SQL string
- a hook dict with `sql` and optional `transaction`
- a list combining strings and hook dicts

`test_post_hook` can also take a structured value with `always`, `on_pass`,
and `on_fail` buckets. Each bucket accepts the same hook payload shapes.

## Generic Test Example

```yaml
models:
  - name: stg_orders
    columns:
      - name: order_id
        data_tests:
          - not_null:
              config:
                meta:
                  test_pre_hook: "insert into audit_log(event) values ('before')"
                  test_post_hook:
                    always: "insert into audit_log(event) values ('always')"
                    on_pass: "insert into audit_log(event) values ('passed')"
```

## Singular Test Example

```sql
{{ config(
    meta={
      "test_pre_hook": [
        "insert into audit_log(event_name) values ('before')"
      ],
      "test_post_hook": {
        "always": [
          "insert into audit_log(event_name) values ('finished')"
        ],
        "on_fail": [
          "insert into audit_log(event_name) values ('failed')"
        ]
      }
    }
) }}
```

## More Examples

Fail-only audit hook:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_fail": "{{ integration_project.insert_audit_log_sql('failed_validation') }}"
      }
    }
) }}
```

Minimal copy-paste success path:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_pass": "{{ data_test_hooks.primary_key(['order_id'], relation=ref('stg_orders')) }}"
      }
    }
) }}

select *
from {{ ref('stg_orders') }}
where order_id is null
```

Minimal copy-paste failure path:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_fail": "insert into audit_log(event_name) values ('failed_validation')"
      }
    }
) }}

select *
from {{ ref('stg_orders') }}
where status = 'returned'
```

Hook dict with `transaction: false`:

```sql
{{ config(
    meta={
      "test_pre_hook": [
        {
          "sql": "{{ integration_project.insert_audit_log_sql('outside_txn') }}",
          "transaction": false
        }
      ]
    }
) }}
```

Relationships test that creates a foreign key after a passing check:

```yaml
models:
  - name: stg_orders
    columns:
      - name: customer_id
        data_tests:
          - relationships:
              arguments:
                to: ref('stg_customers')
                field: customer_id
              config:
                meta:
                  test_post_hook:
                    on_pass: >
                      {{ data_test_hooks.foreign_key(
                          pk_relation=ref('stg_customers'),
                          pk_columns=['customer_id'],
                          fk_relation=ref('stg_orders'),
                          rely=target.type == 'snowflake'
                      ) }}
```

Column-level generic test using the current test column and an explicit relation:

```yaml
models:
  - name: stg_orders
    columns:
      - name: status
        data_tests:
          - not_null:
              config:
                meta:
                  test_post_hook:
                    on_pass: >
                      {{ data_test_hooks.create_not_null(relation=ref('stg_orders')) }}
```

Composite validation that runs multiple generic tests as one dbt test:

```yaml
models:
  - name: mart_orders
    data_tests:
      - data_test_hooks.composite:
          arguments:
            tests:
              - not_null:
                  arguments:
                    column_name: order_id
              - unique:
                  arguments:
                    column_name: order_id
              - accepted_values:
                  arguments:
                    column_name: status
                    values: ["placed", "shipped", "returned"]
              - dbt_utils.expression_is_true:
                  expression: "order_total >= 0"
              - query:
                  name: valid_discount
                  sql: |
                    select *
                    from __model__
                    where discount_amount < 0
          config:
            meta:
              test_post_hook:
                on_fail: "{{ data_test_hooks.restore_relation_from_time_travel(relation=ref('mart_orders')) }}"
```

The composite test returns one failure-summary row per failed child test. Use
the same generic test shape you would use under `data_tests`. Child test
arguments can use current `arguments:` syntax or legacy direct keys. Put
`config:` on the composite test itself, not on child tests.

Use `query` when a condition is easier to write directly than to express as a
generic test. The query must return the failing rows. Composite replaces literal
`__model__` with the relation under test and, for column-level composites,
`__column_name__` with the current column. It does not render arbitrary Jinja
inside the query string.

Column-level composite tests pass the current column into child tests that need
`column_name`, so this is enough:

```yaml
models:
  - name: mart_orders
    columns:
      - name: order_id
        data_tests:
          - data_test_hooks.composite:
              arguments:
                tests:
                  - not_null
                  - unique
                  - query:
                      name: positive_order_id
                      sql: |
                        select *
                        from __model__
                        where __column_name__ <= 0
```

The convenience resolver supports dbt's built-in `not_null`, `unique`,
`accepted_values`, and `relationships` tests. Package tests can use normal
qualified names such as `dbt_utils.expression_is_true` when this package has
explicit support for them. Use `query` for project-specific checks that do not
need to be reusable generic tests.

## Built-In Macros

Create constraints after a successful test:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_pass": "{{ data_test_hooks.primary_key(['id'], relation=ref('my_model')) }}"
      }
    }
) }}
```

Available helper macros:

- `data_test_hooks.composite`
- `data_test_hooks.primary_key(...)`
- `data_test_hooks.create_unique(...)`
- `data_test_hooks.create_not_null(...)`
- `data_test_hooks.foreign_key(...)`
- `data_test_hooks.backup_relation(...)`
- `data_test_hooks.restore_relation(...)`
- `data_test_hooks.drop_backup_relation(...)`
- `data_test_hooks.restore_relation_from_time_travel(...)`

If a validation depends on multiple conditions, use a singular test for fully
custom SQL or the composite generic test when the checks fit supported generic
tests plus inline `query` checks.

## Snowflake Rollback Helpers

Snowflake can use the package as an explicit backup-and-restore helper around a
model deployment flow:

```yaml
models:
  - name: my_incremental_model
    config:
      pre-hook:
        - "{{ data_test_hooks.backup_relation(relation=this) }}"
```

Then, on a failing validation path:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_fail": "{{ data_test_hooks.restore_relation(relation=ref('my_incremental_model')) }}"
      }
    }
) }}
```

And after a successful validation:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_pass": "{{ data_test_hooks.drop_backup_relation(relation=ref('my_incremental_model')) }}"
      }
    }
) }}
```

This stays explicit. The package does not try to infer which dbt statement to
rewind or what model strategy just ran. On Snowflake, the current
implementation uses clone/swap semantics under the hood.

This workflow is table-only right now. It is meant for Snowflake table models,
including incrementals that materialize to tables. Views, dynamic tables, and
other relation types raise a compiler error instead of attempting a partial
rollback.

When `backup_relation=` is omitted, the helpers create the backup in the same
database and schema as the live relation using dbt's native backup naming
convention. Pass `backup_suffix=` if you need a different suffix for a
particular flow.

## Snowflake Time Travel Restore

For stateful table models, Snowflake can restore rows from Time Travel when a
validation test fails:

```yaml
models:
  - name: mart_orders
    data_tests:
      - assert_valid_orders:
          config:
            meta:
              test_post_hook:
                on_fail: >
                  {{ data_test_hooks.restore_relation_from_time_travel(
                      relation=ref('mart_orders')
                  ) }}
```

When `timestamp=` is omitted, the helper uses dbt's `run_started_at` value and
executes an `insert overwrite` from the table's Time Travel state before the
current invocation started. That makes it useful for a `dbt build` flow where
an incremental model updates an existing table and a downstream test rejects
the new rows.

This helper only works when the target table already existed before the dbt
invocation. It restores rows into the current table shape, so use the
clone-based rollback helpers instead when a run may create, replace, drop, or
change columns. Missing relations raise by default; pass
`ignore_missing_relation=true` only if a missing table is an acceptable no-op
for that specific hook.

## Macro Reference Files

The package ships dbt-docs metadata next to the implementation SQL:

- [`macros/test_hooks/macro_docs.yml`](../macros/test_hooks/macro_docs.yml)
- [`macros/materializations/tests/materialization_docs.yml`](../macros/materializations/tests/materialization_docs.yml)

For day-to-day use, start with the public helper macros listed above. The YAML
files also include lower-level implementation helpers because dbt docs reads
macro metadata directly from the package.
