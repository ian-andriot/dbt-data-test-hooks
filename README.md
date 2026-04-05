# dbt-data-test-hooks

`dbt-data-test-hooks` is a dbt package that overrides the default `test`
materialization to add dbt-style pre-hooks plus conditional post-hooks for data
tests.

## Features

- Preserves dbt's default test behavior for singular and generic tests
- Adds namespaced test hook configs under `config.meta.dbt_data_test_hooks`
- Ships a narrow wait pre-hook macro for test orchestration
- Ships primitive constraint post-hook macros with DuckDB and Snowflake support

## Status

This repository currently targets:

- DuckDB as the primary integration-test adapter
- Snowflake for first-cycle adapter-dispatched constraint support

## Development

The integration suite is pytest-based and drives dbt CLI runs against a local
test project under `integration_tests/project`.

Run the local DuckDB suite with:

```bash
uv run pytest tests/test_baseline_behavior.py tests/test_hooks.py tests/test_constraints_and_wait.py -q
```

Run the gated Snowflake constraint suite with:

```bash
uv run pytest tests/test_snowflake_constraints.py -q
```

The Snowflake suite skips automatically unless these environment variables are
set: `SNOWFLAKE_ACCOUNT`, `SNOWFLAKE_USER`, `SNOWFLAKE_PASSWORD`,
`SNOWFLAKE_DATABASE`, `SNOWFLAKE_WAREHOUSE`, and `SNOWFLAKE_SCHEMA`.

## Activation

Configure dbt dispatch so the `dbt` namespace resolves this package before the
built-in macros:

```yaml
dispatch:
  - macro_namespace: dbt
    search_order: ["dbt_data_test_hooks", "dbt"]

flags:
  require_explicit_package_overrides_for_builtin_materializations: false
```

## Hook Examples

Singular tests can use the same hook shapes that models support:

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

Built-in helper macros are intended to be called from those hook lists:

```sql
{{ config(
    meta={
      "dbt_data_test_hooks": {
        "pre_hook": "{{ dbt_data_test_hooks.wait_for_tests_completion(['upstream_test']) }}",
        "post_hook_on_pass": "{{ dbt_data_test_hooks.create_primary_key(['id'], relation=ref('my_model')) }}"
      }
    }
) }}
```

Constraint helper defaults are intentionally narrow in v1:

- `relation=` defaults only when dbt exposes the attached model relation in the
  current hook context; otherwise pass it explicitly.
- `columns=` defaults to the current `column_name` when dbt exposes it, which is
  primarily useful for generic column tests.
