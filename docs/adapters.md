# Adapter Support

## Support Matrix

| Adapter | Test Override | Conditional Hooks | PK | UNIQUE | NOT NULL | CHECK | FK | Clone Rollback | Time Travel Restore | `RELY` | Validation |
|---|---|---|---|---|---|---|---|---|---|---|---|
| DuckDB | Yes | Yes | Yes | Yes | Yes | Validate only | No | No | No | No | Local CI |
| Snowflake | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Manual/scheduled |
| Other adapters | No | No | No | No | No | No | No | No | No | No | Runtime fail-fast CI with Postgres |

## Tested Versions

| Package | Version |
|---|---|
| dbt-core | 1.11.7 |
| dbt-duckdb | 1.10.1 |
| dbt-snowflake | 1.11.3 |

The supported dbt Core range is `>=1.10.0, <2.0.0`. dbt Core 1.9 is not
supported because this package uses the modern `arguments:` property for generic
data tests.

Compatibility CI runs the DuckDB integration suite against dbt Core `1.10` and
`1.11`.

## Runtime Support Matrix

| Feature | Support |
|---|---|
| Singular tests | Yes |
| Generic tests | Yes |
| String hook payloads | Yes |
| Hook dict payloads | Yes |
| List hook payloads | Yes |
| `transaction: false` hook dicts | Yes |
| Composite standard generic tests | Yes |
| Composite inline `query` tests | Yes |
| Arbitrary nested generic test macros | No |
| Root-project shim setup | Yes |
| Deprecated behavior-flag setup | Yes, but not recommended |
| Fusion parse readiness | CI signal only |

## Adapter Policy

DuckDB and Snowflake are the only adapters with package support right now.
DuckDB is the local validation harness. Snowflake is the warehouse target for
constraint and rollback behavior. Other adapters are unsupported unless this
repository has explicit runtime coverage for them.

Unsupported adapters are expected to fail fast for helper macros. Do not treat
the default dispatched implementations as best-effort SQL generation.

## DuckDB

DuckDB is the local development and test harness. It is useful for verifying
hook routing, inference, and basic constraint behavior without a warehouse.

- primary keys via `alter table ... add primary key`
- unique constraints via `create unique index`
- not null via `alter table ... alter column ... set not null`
- check helpers validate existing rows but do not create a persistent constraint
  because DuckDB does not support adding CHECK constraints through `alter table`
- foreign keys skipped because DuckDB does not support adding them through
  `alter table`

DuckDB does not stand in for Snowflake. It does not cover warehouses that can
add foreign keys, enforce post-create CHECK constraints, support `RELY`, or run
rollback helpers.

Composite tests run on DuckDB through the same overridden test materialization.
The integration suite covers model-level and column-level composites, including
inline `query` tests.

## Snowflake

Snowflake is the primary warehouse target for constraint and rollback behavior.
It is covered by a gated integration test that requires credentials.

- primary key, unique, and foreign key helpers support `rely=`
- not null uses Snowflake column modification syntax
- check constraints use `alter table ... add constraint ... check (...) enable
  novalidate` and are enforced for future DML; see Snowflake's
  [CHECK constraints](https://docs.snowflake.com/en/sql-reference/constraints-overview#check-constraints)
  notes
- clone rollback helpers use clone/swap semantics
- rollback helpers are table-only today; views and dynamic tables fail fast
- Time Travel restore uses `insert overwrite` against the table state before
  `run_started_at` by default
- validation is manual or scheduled instead of routine PR CI because it needs a
  live Snowflake warehouse

Snowflake is the warehouse where this package's pass/fail routing matters most
for constraints because `RELY` and non-`RELY` are both valid outcomes.

Rollback helpers are operational tools, not general-purpose test cleanup. Keep
them on explicit fail paths and review the target relation before using them in
shared environments.

## Fusion

Fusion readiness is tracked as parse compatibility in CI. That job installs the
public Fusion CLI, points it at a minimal Snowflake-style profile, and runs
`dbt parse`.

That check is useful because this package overrides dbt's built-in test
materialization. It is not a runtime support claim for Fusion execution.

## Constraint Helper Defaults

Constraint helper defaults in the first release:

- `relation=` defaults only when dbt exposes the attached model relation in the
  current hook context; otherwise pass it explicitly
- `columns=` defaults to the current `column_name` when dbt exposes it, which is
  primarily useful for generic column tests
- `create_check()` can also infer `values=` from `accepted_values`; pass
  `expression=` explicitly for any other CHECK shape
- unsupported adapters should be treated as unsupported; the package does not
  try to provide best-effort fallback behavior outside DuckDB and Snowflake
- constraint helpers are idempotent for generated or explicitly supplied names
  where adapter behavior allows this package to detect or ignore existing state
- explicit `constraint_name=` values are treated as the idempotency key; the
  helpers do not compare full constraint definitions
- Postgres is used in CI to verify unsupported constraint helpers fail with a
  clear compiler error instead of silently doing nothing
- composite tests are package-level SQL generation and currently support dbt's
  standard generic tests and inline `query` tests; they do not discover
  arbitrary generic test macros from project vars
