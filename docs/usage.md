# Usage

## Hook Config Shape

All package-managed hook configs live under:

```yaml
config:
  meta:
    dbt_data_test_hooks: ...
```

Supported keys under `config.meta.dbt_data_test_hooks`:

- `pre_hook`
- `post_hook`
- `post_hook_on_pass`
- `post_hook_on_fail`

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
                  dbt_data_test_hooks:
                    pre_hook: "insert into audit_log(event) values ('before')"
                    post_hook: "insert into audit_log(event) values ('always')"
                    post_hook_on_pass: "insert into audit_log(event) values ('passed')"
```

## Singular Test Example

```sql
{{ config(
    meta={
      "dbt_data_test_hooks": {
        "pre_hook": [
          "insert into audit_log(event_name) values ('before')"
        ],
        "post_hook_on_fail": [
          "insert into audit_log(event_name) values ('failed')"
        ],
        "post_hook": [
          "insert into audit_log(event_name) values ('finished')"
        ]
      }
    }
) }}
```

## Built-In Macros

Wait for one or more test failure relations to exist before continuing:

```sql
{{ config(
    meta={
      "dbt_data_test_hooks": {
        "pre_hook": "{{ dbt_data_test_hooks.wait_for_tests_completion(['upstream_test']) }}"
      }
    }
) }}
```

Create constraints after a successful test:

```sql
{{ config(
    meta={
      "dbt_data_test_hooks": {
        "post_hook_on_pass": "{{ dbt_data_test_hooks.create_primary_key(['id'], relation=ref('my_model')) }}"
      }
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
