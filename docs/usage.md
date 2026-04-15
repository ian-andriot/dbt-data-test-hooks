# Usage

This page covers hook syntax and common helper macro patterns. For setup, see
[Installation](installation.md). For adapter-specific behavior, check
[Adapter Support](adapters.md) before relying on a helper in production.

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

Post-hook buckets follow dbt's test status fields:

- `always` runs after the test SQL for pass, warn, and fail results
- `on_pass` runs when the test does not meet `warn_if` or `error_if`
- `on_fail` runs when the test meets `error_if`

Warned tests do not run `on_fail`. Use `always` for audit SQL that should run
for warnings too.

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

Singular tests do not have a single attached model in the same way generic
model and column tests do. If a singular test references more than one relation,
pass the target relation to helper macros explicitly:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_pass": "{{ data_test_hooks.create_not_null(['order_id'], relation=ref('stg_orders')) }}"
      }
    }
) }}

select *
from {{ ref('stg_orders') }} orders
left join {{ ref('stg_customers') }} customers
  on orders.customer_id = customers.customer_id
where customers.customer_id is null
```

Without `relation=ref('stg_orders')`, the package refuses to guess which
relation should receive the hook side effect.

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

```yaml
models:
  - name: stg_orders
    columns:
      - name: order_id
        data_tests:
          - not_null:
              config:
                meta:
                  test_post_hook:
                    on_pass: "{{ data_test_hooks.create_not_null() }}"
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

Relationships test that creates a foreign key after a passing test:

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
                          rely=target.type == 'snowflake'
                      ) }}
```

Column-level generic test using the current test column and relation:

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
                      {{ data_test_hooks.create_not_null() }}
```

For attached generic tests, constraint helpers can usually infer the tested
relation and current column. Keep explicit `relation=` and `columns=` for
singular tests, model hooks, or custom tests where dbt does not expose an
attached node.

Accepted-values test that creates a Snowflake `CHECK` constraint after passing:

```yaml
models:
  - name: stg_orders
    columns:
      - name: status
        data_tests:
          - accepted_values:
              arguments:
                values: ["placed", "returned"]
              config:
                meta:
                  test_post_hook:
                    on_pass: >
                      {{ data_test_hooks.create_check() }}
```

`create_check()` can infer the current test column and accepted values from an
attached model or column `accepted_values` test. Singular tests and model hooks
do not always expose that context, so pass `relation=`, `columns=`, `values=`,
or `expression=` explicitly there. The helper uses Snowflake
`enable novalidate` by default for existing tables. The accepted-values test
already checked current rows, and the constraint enforces future DML.

For composite validations that combine several tests into one dbt test result,
see [Composite Data Tests](composite.md).

## Built-In Macros

Create constraints after a successful test:

```yaml
models:
  - name: my_model
    columns:
      - name: id
        data_tests:
          - unique:
              config:
                meta:
                  test_post_hook:
                    on_pass: "{{ data_test_hooks.primary_key() }}"
```

Available helper macros:

- `data_test_hooks.composite`
- `data_test_hooks.primary_key(...)`
- `data_test_hooks.create_unique(...)`
- `data_test_hooks.create_not_null(...)`
- `data_test_hooks.create_check(...)`
- `data_test_hooks.foreign_key(...)`
- `data_test_hooks.backup_relation(...)`
- `data_test_hooks.restore_relation(...)`
- `data_test_hooks.drop_backup_relation(...)`
- `data_test_hooks.restore_relation_from_time_travel(...)`

Constraint helper behavior varies by adapter. DuckDB is the local validation
path, while Snowflake has the broader constraint and rollback implementation;
see [Adapter Support](adapters.md) for the feature matrix.

Constraint helpers are idempotent for generated or explicitly supplied names
where adapter behavior allows this package to detect or ignore existing state.
Use them for deployment or migration flows where the side effect is expected,
not as a default on every local test run.

If a validation depends on multiple tests, use a singular test for fully custom
SQL or the composite generic test when the validation fits supported generic
tests plus inline `query` tests.

For composite syntax and supported child tests, see
[Composite Data Tests](composite.md). For Snowflake rollback flows, see
[Snowflake Rollback](snowflake-rollback.md).

## Model Hooks

The constraint and rollback macros return or execute SQL and can be used from
dbt model hooks when the arguments are explicit. In that context there is no
test result, so `on_pass` and `on_fail` do not apply, and helpers cannot infer
`values=` from an `accepted_values` test.

Example model post-hook:

```yaml
models:
  - name: stg_orders
    config:
      post-hook:
        - "{{ data_test_hooks.create_check(expression=\"status in ('placed', 'returned')\", relation=this) }}"
```

## Macro Reference Files

The package ships dbt-docs metadata next to the implementation SQL:

- [`macros/materializations/tests/materialization_docs.yml`](../macros/materializations/tests/materialization_docs.yml)
- [`macros/test_hooks/composite_docs.yml`](../macros/test_hooks/composite_docs.yml)
- [`macros/test_hooks/constraints/public_docs.yml`](../macros/test_hooks/constraints/public_docs.yml)
- [`macros/test_hooks/rollback/rollback_docs.yml`](../macros/test_hooks/rollback/rollback_docs.yml)

For day-to-day use, start with the public helper macros listed above. The YAML
files also include lower-level implementation helpers because dbt docs reads
macro metadata directly from the package.
