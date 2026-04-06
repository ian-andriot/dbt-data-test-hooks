# Adapter Support

## Support Matrix

| Adapter | Status | Notes |
|---|---|---|
| DuckDB | Tested | Primary local integration path |
| Snowflake | Implemented, gated validation | Constraint helpers and `rely=` support exist; live validation is maintainer-triggered |
| Other adapters | Not yet specialized | Default materialization flow may still work, but adapter-specific constraint macros are not implemented |

## DuckDB

DuckDB is the primary local validation path and is fully exercised in the
integration suite.

Current behavior:

- primary keys via `ALTER TABLE ... ADD PRIMARY KEY`
- unique constraints via `CREATE UNIQUE INDEX`
- not null via `ALTER TABLE ... ALTER COLUMN ... SET NOT NULL`
- foreign keys intentionally skipped because DuckDB does not support adding them
  through `ALTER TABLE`

## Snowflake

Snowflake support is implemented and covered by a gated integration test.

Current behavior:

- primary key, unique, and foreign key helpers support `rely=`
- not null uses Snowflake column modification syntax
- validation is manual or scheduled rather than routine PR CI to avoid burning
  trial-account credits

## Constraint Helper Defaults

Constraint helper defaults are intentionally narrow in v1:

- `relation=` defaults only when dbt exposes the attached model relation in the
  current hook context; otherwise pass it explicitly
- `columns=` defaults to the current `column_name` when dbt exposes it, which is
  primarily useful for generic column tests
