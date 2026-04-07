# Usage

## Hook Config Shape

All package-managed hook configs live under:

```yaml
config:
  meta:
    test_pre_hook: ...
    test_post_hook: ...
    test_post_hook_on_pass: ...
    test_post_hook_on_fail: ...
```

Supported keys under `config.meta`:

- `test_pre_hook`
- `test_post_hook`
- `test_post_hook_on_pass`
- `test_post_hook_on_fail`

Each hook key accepts the same shapes as dbt's native model hooks:

- a single SQL string
- a hook dict with `sql` and optional `transaction`
- a list combining strings and hook dicts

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
                  test_post_hook: "insert into audit_log(event) values ('always')"
                  test_post_hook_on_pass: "insert into audit_log(event) values ('passed')"
```

## Singular Test Example

```sql
{{ config(
    meta={
      "test_pre_hook": [
        "insert into audit_log(event_name) values ('before')"
      ],
      "test_post_hook_on_fail": [
        "insert into audit_log(event_name) values ('failed')"
      ],
      "test_post_hook": [
        "insert into audit_log(event_name) values ('finished')"
      ]
    }
) }}
```

## More Examples

Fail-only audit hook:

```sql
{{ config(
    meta={
      "test_post_hook_on_fail": "{{ integration_project.insert_audit_log_sql('failed_validation') }}"
    }
) }}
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
                  test_post_hook_on_pass: >
                    {{ dbt_data_test_hooks.create_foreign_key(
                        pk_relation=ref('stg_customers'),
                        pk_columns=['customer_id'],
                        fk_relation=ref('stg_orders'),
                        rely=target.type == 'snowflake'
                    ) }}
```

Column-level generic test using default column inference:

```yaml
models:
  - name: stg_orders
    columns:
      - name: status
        data_tests:
          - not_null:
              config:
                meta:
                  test_post_hook_on_pass: >
                    {{ dbt_data_test_hooks.create_not_null(relation=ref('stg_orders')) }}
```

## Built-In Macros

Wait for one or more test failure relations to exist before continuing:

```sql
{{ config(
    meta={
      "test_pre_hook": "{{ dbt_data_test_hooks.wait_for_tests_completion(['upstream_test']) }}"
    }
) }}
```

Wait for multiple tests before continuing:

```sql
{{ config(
    meta={
      "test_pre_hook": "{{ dbt_data_test_hooks.wait_for_tests_completion(['orders_not_null', 'customers_unique'], max_attempts=10) }}"
    }
) }}
```

Create constraints after a successful test:

```sql
{{ config(
    meta={
      "test_post_hook_on_pass": "{{ dbt_data_test_hooks.create_primary_key(['id'], relation=ref('my_model')) }}"
    }
) }}
```

Available helper macros:

- `dbt_data_test_hooks.wait_for_tests_completion(...)`
- `dbt_data_test_hooks.create_primary_key(...)`
- `dbt_data_test_hooks.create_unique(...)`
- `dbt_data_test_hooks.create_not_null(...)`
- `dbt_data_test_hooks.create_foreign_key(...)`

If you want dbt-docs style reference pages, the package also ships macro docs
next to the implementation SQL:

- [`macros/test_hooks/macro_docs.yml`](../macros/test_hooks/macro_docs.yml)
- [`macros/materializations/tests/materialization_docs.yml`](../macros/materializations/tests/materialization_docs.yml)

Those files cover the public macros, the internal helpers that support the
override, and the generated `materialization_test_*` entry points dbt uses
internally for the test materializations.
