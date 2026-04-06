# Changelog

## 0.1.0

Initial release of `dbt-data-test-hooks`.

Highlights:

- overrides dbt's default `test` materialization
- adds namespaced test hook config under `config.meta.dbt_data_test_hooks`
- supports `pre_hook`, `post_hook`, `post_hook_on_pass`, and `post_hook_on_fail`
- includes `wait_for_tests_completion(...)`
- includes primitive constraint helpers for primary key, unique, not null, and foreign key creation
- validates DuckDB locally and provides gated Snowflake validation, including Snowflake `RELY` support
