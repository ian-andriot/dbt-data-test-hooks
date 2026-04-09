# Changelog

## 0.1.0

Initial release of `dbt-data-test-hooks`.

Highlights:

- overrides dbt's default `test` materialization
- adds test hook config under `config.meta.test_*`
- supports `test_pre_hook` plus structured `test_post_hook` buckets for `always`, `on_pass`, and `on_fail`
- includes `wait_for_tests(...)`
- includes primitive constraint helpers for primary key, unique, not null, and foreign key creation
- includes Snowflake-only backup, restore, and backup cleanup helpers for explicit rollback flows
- validates DuckDB locally, provides gated Snowflake validation, and supports the explicit root-project materialization shim setup path
