# Adapter Support

## Support Matrix

| Adapter | Test Override | Conditional Hooks | Wait Hook | PK | UNIQUE | NOT NULL | FK | Backup/Restore | `RELY` | Validation |
|---|---|---|---|---|---|---|---|---|---|
| DuckDB | Yes | Yes | Yes | Yes | Yes | Yes | No | No | No | Local CI |
| Snowflake | Yes | Yes | No | Yes | Yes | Yes | Yes | Yes | Yes | Manual/scheduled |
| Other adapters | No | No | No | No | No | No | No | No | No | None |

## Tested Versions

| Package | Version |
|---|---|
| dbt-core | 1.11.7 |
| dbt-duckdb | 1.10.1 |
| dbt-snowflake | 1.11.3 |

## Runtime Support Matrix

| Feature | Support |
|---|---|
| Singular tests | Yes |
| Generic tests | Yes |
| String hook payloads | Yes |
| Hook dict payloads | Yes |
| List hook payloads | Yes |
| `transaction: false` hook dicts | Yes |
| Root-project shim setup | Yes |
| Deprecated behavior-flag setup | Yes, but not recommended |

## DuckDB

DuckDB is the local development path and is fully exercised in the integration
suite.

- primary keys via `ALTER TABLE ... ADD PRIMARY KEY`
- unique constraints via `CREATE UNIQUE INDEX`
- not null via `ALTER TABLE ... ALTER COLUMN ... SET NOT NULL`
- `wait_for_tests(...)` via `select pg_sleep(...)` polling between attempts
- foreign keys skipped because DuckDB does not support adding them through
  `ALTER TABLE`

DuckDB covers hook behavior, PK/UK/not-null checks, and local development. It
does not cover warehouses that can add foreign keys after the fact.

## Snowflake

Snowflake support is implemented and covered by a gated integration test.

- primary key, unique, and foreign key helpers support `rely=`
- not null uses Snowflake column modification syntax
- `wait_for_tests(...)` is not supported
- backup and restore helpers use clone/swap semantics for explicit rollback flows
- backup and restore are table-only today; views and dynamic tables fail fast
- validation is manual or scheduled instead of routine PR CI to avoid burning
  trial-account credits

Snowflake is the warehouse where this package's pass/fail routing matters most
for constraints because `RELY` and non-`RELY` are both valid outcomes.

## Constraint Helper Defaults

Constraint helper defaults in the first release:

- `relation=` defaults only when dbt exposes the attached model relation in the
  current hook context; otherwise pass it explicitly
- `columns=` defaults to the current `column_name` when dbt exposes it, which is
  primarily useful for generic column tests
- unsupported adapters should be treated as unsupported; the package does not
  try to provide best-effort fallback behavior outside DuckDB and Snowflake
