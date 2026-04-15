# Snowflake Rollback

Snowflake rollback helpers are for explicit deployment flows where a validation
test decides whether a table change should remain in place.

These helpers can replace or overwrite table data. Keep them on explicit
`on_fail` hooks unless the job is intentionally designed to restore the table
unconditionally.

There are two supported patterns:

- clone/swap rollback for table replacement or broader object rollback
- Time Travel restore for stateful tables where rows should go back to the
  state before the dbt invocation

## Clone/Swap Rollback

Use `backup_relation` before a risky model change:

```yaml
models:
  - name: my_incremental_model
    config:
      pre-hook:
        - "{{ data_test_hooks.backup_relation() }}"
```

Restore the backup when a validation fails:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_fail": "{{ data_test_hooks.restore_relation() }}"
      }
    }
) }}
```

Drop the backup when validation passes:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_pass": "{{ data_test_hooks.drop_backup_relation() }}"
      }
    }
) }}
```

Rollback helpers resolve the target relation automatically in two common
contexts:

- model hooks, where dbt exposes `this`
- model-attached or column-attached data tests that reference exactly one model
  or source relation

Pass `relation=` explicitly for singular tests, tests that join multiple
relations, or any hook context where dbt cannot expose a single target relation.

This stays explicit. The package does not try to infer which dbt statement to
rewind or what model strategy just ran. On Snowflake, the implementation uses
clone/swap semantics underneath.

This workflow is table-only right now. It is meant for Snowflake table models,
including incrementals that materialize to tables. Views, dynamic tables, and
other relation types raise a compiler error instead of attempting a partial
rollback.

When `backup_relation=` is omitted, the helpers create the backup in the same
database and schema as the live relation using dbt's native backup naming
convention. Pass `backup_suffix=` if you need a different suffix for a specific
flow.

Do not run clone/swap helpers as broad project-level hooks. They should be tied
to the model or validation flow that owns the target table.

## Time Travel Restore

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
                on_fail: "{{ data_test_hooks.restore_relation_from_time_travel() }}"
```

When `timestamp=` is omitted, the helper uses dbt's `run_started_at` value and
executes an `insert overwrite` from the table's Time Travel state before the
current invocation started. That makes it useful for a `dbt build` flow where
an incremental model updates an existing table and a downstream test rejects
the new rows.

This pairs best with dbt's Snowflake incremental
[`insert_overwrite` strategy](https://docs.getdbt.com/reference/resource-configs/snowflake-configs?version=1.11#merge-behavior-incremental-models),
where the model writes into an existing table instead of replacing the table
object. The rollback helper uses the same table-preserving idea: overwrite the
current table contents from the table's pre-run Time Travel state.

This helper only works when the target table already existed before the dbt
invocation. It restores rows into the current table shape, so use clone/swap
rollback instead when a run may create, replace, drop, or change columns.
Regular dbt table models usually run as create-or-replace operations, so the
old object is not a clean row-state target for this helper. Incremental table
models are the safer fit because the table object remains in place and the
failed run changed its rows.

Missing relations raise by default. Pass `ignore_missing_relation=true` only if
a missing table is an acceptable no-op for that specific hook.

Do not use Time Travel restore for a model that may create, replace, drop, or
change the target table shape in the same invocation. The helper overwrites rows
in the current table from a historical snapshot; it is not an object-level
rollback mechanism.

## Choosing A Pattern

Use clone/swap rollback when:

- the model may be created or replaced
- schema changes are possible
- you want object-level rollback semantics

Use Time Travel restore when:

- the table already exists
- the table shape is expected to stay compatible
- the failed validation should revert row state to before the current dbt run

## Failed-Row Handling

Rollback is not the only way to handle bad writes. If the desired behavior is
"load good rows, keep bad rows for inspection," Snowflake's
[DML error logging and error tables](https://docs.snowflake.com/en/user-guide/data-load-overview#error-logging-and-error-tables)
are the broader native feature to evaluate. They apply to supported DML/load
operations, not just CHECK constraints. Enable `ERROR_LOGGING = true` on the
base table and keep `OPT_OUT_ERROR_LOGGING = false` for the session; failed rows
are available through `ERROR_TABLE(<base_table>)`.

That is a different design from this package's hook helpers. Hook-based
rollback assumes the write either stays or gets reverted after a validation
result. Error logging assumes the write path itself is allowed to keep valid
rows while routing failed rows elsewhere. For dbt model SQL, that usually means
writing into a base table configured for DML error logging, or using an explicit
split pattern that writes valid rows into the target relation and invalid rows
into an error relation.
