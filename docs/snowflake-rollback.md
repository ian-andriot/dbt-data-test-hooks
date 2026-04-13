# Snowflake Rollback

Snowflake rollback helpers are for explicit deployment flows where a validation
test decides whether a table change should remain in place.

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
        - "{{ data_test_hooks.backup_relation(relation=this) }}"
```

Restore the backup when a validation fails:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_fail": "{{ data_test_hooks.restore_relation(relation=ref('my_incremental_model')) }}"
      }
    }
) }}
```

Drop the backup when validation passes:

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
                on_fail: >
                  {{ data_test_hooks.restore_relation_from_time_travel(
                      relation=ref('mart_orders')
                  ) }}
```

When `timestamp=` is omitted, the helper uses dbt's `run_started_at` value and
executes an `insert overwrite` from the table's Time Travel state before the
current invocation started. That makes it useful for a `dbt build` flow where
an incremental model updates an existing table and a downstream test rejects
the new rows.

This helper only works when the target table already existed before the dbt
invocation. It restores rows into the current table shape, so use clone/swap
rollback instead when a run may create, replace, drop, or change columns.

Missing relations raise by default. Pass `ignore_missing_relation=true` only if
a missing table is an acceptable no-op for that specific hook.

## Choosing A Pattern

Use clone/swap rollback when:

- the model may be created or replaced
- schema changes are possible
- you want object-level rollback semantics

Use Time Travel restore when:

- the table already exists
- the table shape is expected to stay compatible
- the failed validation should revert row state to before the current dbt run
