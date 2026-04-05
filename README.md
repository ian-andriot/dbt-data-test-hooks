# dbt-data-test-hooks

`dbt-data-test-hooks` is a dbt package that overrides the default `test`
materialization to add dbt-style pre-hooks plus conditional post-hooks for data
tests.

## Features

- Preserves dbt's default test behavior for singular and generic tests
- Adds `pre_hook`, `post_hook`, `post_hook_always`, `post_hook_on_pass`, and
  `post_hook_on_fail` configs to tests
- Ships a narrow wait pre-hook macro for test orchestration
- Ships primitive constraint post-hook macros with DuckDB and Snowflake support

## Status

This repository currently targets:

- DuckDB as the primary integration-test adapter
- Snowflake for first-cycle adapter-dispatched constraint support

## Development

The integration suite is pytest-based and drives dbt CLI runs against a local
test project under `integration_tests/project`.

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
