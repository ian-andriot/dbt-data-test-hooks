# Adapter Support

## Support Matrix

| Adapter | Status | Notes |
|---|---|---|
| DuckDB | Tested | Default local path |
| Snowflake | Implemented, gated validation | Constraint helpers and `rely=` support exist; live validation is maintainer-triggered |
| Other adapters | Not yet specialized | Default materialization flow may still work, but adapter-specific constraint macros are not implemented |

## DuckDB

DuckDB is the local development path and is fully exercised in the integration
suite.

- primary keys via `ALTER TABLE ... ADD PRIMARY KEY`
- unique constraints via `CREATE UNIQUE INDEX`
- not null via `ALTER TABLE ... ALTER COLUMN ... SET NOT NULL`
- foreign keys skipped because DuckDB does not support adding them through
  `ALTER TABLE`

That means DuckDB is good for hook behavior, PK/UK/not-null checks, and local
development. It is not a complete stand-in for warehouses that support
post-hoc foreign key DDL.

## Snowflake

Snowflake support is implemented and covered by a gated integration test.

- primary key, unique, and foreign key helpers support `rely=`
- not null uses Snowflake column modification syntax
- validation is manual or scheduled rather than routine PR CI to avoid burning
  trial-account credits

Snowflake is the warehouse where this package's pass/fail routing matters most
for constraints because `RELY` and non-`RELY` are both valid outcomes.

## Constraint Helper Defaults

Constraint helper defaults are kept small in the first release:

- `relation=` defaults only when dbt exposes the attached model relation in the
  current hook context; otherwise pass it explicitly
- `columns=` defaults to the current `column_name` when dbt exposes it, which is
  primarily useful for generic column tests
