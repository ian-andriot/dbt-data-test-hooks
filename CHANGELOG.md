# Changelog

## 0.1.0

Initial release of `dbt-data-test-hooks`.

Highlights:

- overrides dbt's default `test` materialization
- adds test hook config under `config.meta.test_*`
- supports `test_pre_hook`, `test_post_hook`, `test_post_hook_on_pass`, and `test_post_hook_on_fail`
- includes `wait_for_tests_completion(...)`
- includes primitive constraint helpers for primary key, unique, not null, and foreign key creation
- validates DuckDB locally, provides gated Snowflake validation, and supports the explicit root-project materialization shim activation path
