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

## Built-In Macros

Wait for one or more test failure relations to exist before continuing:

```sql
{{ config(
    meta={
      "test_pre_hook": "{{ data_test_hooks.wait_for_tests(['upstream_test']) }}"
    }
) }}
```

Use this sparingly. The wait hook polls inside the current dbt test execution,
so heavy use can tie up threads and make runs look stalled. If you need more
than a small amount of sequencing, prefer a singular test or a higher-level
orchestration step instead. `wait_for_tests(...)` currently supports DuckDB only.

Wait for multiple tests before continuing:

```sql
{{ config(
    meta={
      "test_pre_hook": "{{ data_test_hooks.wait_for_tests(['orders_not_null', 'customers_unique'], max_attempts=10) }}"
    }
) }}
```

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

- `data_test_hooks.wait_for_tests(...)`
- `data_test_hooks.primary_key(...)`
- `data_test_hooks.create_unique(...)`
- `data_test_hooks.create_not_null(...)`
- `data_test_hooks.foreign_key(...)`
- `data_test_hooks.backup_relation(...)`
- `data_test_hooks.restore_relation(...)`
- `data_test_hooks.drop_backup_relation(...)`

## Snowflake Backup and Restore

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

If you want dbt-docs style reference pages, the package also ships macro docs
next to the implementation SQL:

- [`macros/test_hooks/macro_docs.yml`](../macros/test_hooks/macro_docs.yml)
- [`macros/materializations/tests/materialization_docs.yml`](../macros/materializations/tests/materialization_docs.yml)

Those files cover the public macros, the internal helpers that support the
override, and the generated `materialization_test_*` entry points dbt uses
internally for the test materializations.
