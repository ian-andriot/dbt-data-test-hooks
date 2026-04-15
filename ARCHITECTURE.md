# Architecture

`dbt-data-test-hooks` overrides dbt's built-in `test` materialization at the
package level. The package keeps the upstream control flow and adds only the
hook resolution and post-test behavior needed for this package.

## Attribution

The package started by forking dbt's upstream default `test`
materialization. Keeping that shape makes upstream diffs easier to review when
dbt changes its test materialization.

The implementation was also informed by:

- dbt's Snowflake-specific wrapper around the default test materialization
- the general constraint automation approach used by `dbt_constraints`

## Goals

- Preserve default dbt data test behavior for singular and generic tests
- Add test-level hook behavior without inventing a new hook payload shape
- Keep package-specific config concise under `config.meta.test_*`
- Support adapter-dispatched post-test constraint creation
- Exercise DuckDB locally and keep Snowflake coverage gated but real

## Design Tradeoffs

- The package keeps the `test` materialization close to upstream dbt code
  instead of introducing a separate test runner. That keeps the diff smaller
  and reduces the chance of drifting from dbt's built-in semantics.
- The recommended setup uses a root-project shim instead of the older behavior
  flag. That follows dbt's current direction for built-in materialization
  overrides and avoids depending on a deprecated path.
- Package-managed hooks live under `config.meta.test_*` instead of top-level
  config keys. That keeps the hook payloads dbt-native while still making it
  clear that these keys belong to this package.
- Constraint creation stays adapter-dispatched and separate from the
  materialization itself. The materialization decides when hooks run; adapter
  macros decide what SQL is issued.
- Composite data tests are handled as SQL generation inside a generic test
  macro. They support a bounded set of child test forms instead of trying to
  become a general-purpose dbt test runner.

## Materialization Flow

```mermaid
flowchart LR
  subgraph Config["Test Config"]
    A["meta.test_*"]
  end

  subgraph Materialization["Overridden test materialization"]
    B["Normalize hook payloads"]
    C["Run pre-hooks"]
    D["Execute dbt test SQL"]
    E{"Test status"}
    F["Always hooks"]
    G["Pass hooks"]
    H["Fail hooks"]
  end

  subgraph Outcome["Follow-up"]
    I["Adapter-dispatched macros"]
    J["Constraints / audit / rollback"]
  end

  A --> B
  B --> C
  C --> D
  D --> E
  E -->|Pass| F
  E -->|Pass| G
  E -->|Warn| F
  E -->|Fail| F
  E -->|Fail| H
  F --> I
  G --> I
  H --> I
  I --> J

  classDef config fill:#e8f1ff,stroke:#2f5ea8,stroke-width:1px,color:#10233f;
  classDef core fill:#eef7ee,stroke:#2f7d4a,stroke-width:1px,color:#123222;
  classDef branch fill:#fff4e5,stroke:#b26b00,stroke-width:1px,color:#4a2a00;
  classDef outcome fill:#f3e8ff,stroke:#7e57c2,stroke-width:1px,color:#2d164f;

  class A config;
  class B,C,D core;
  class E,F,G,H branch;
  class I,J outcome;
```

The key implementation point is [test.sql](macros/materializations/tests/test.sql).

It still performs dbt’s baseline responsibilities:

- preserves `store_failures` and `store_failures_as`
- preserves `limit`, `fail_calc`, `warn_if`, `error_if`, and `sql_header`
- returns the same `relations` contract expected from dbt test materializations

The package-specific addition is the hook resolution step based on
`config.meta.test_*`.

## Config Resolution

Package-managed hook keys are read only from:

```yaml
config:
  meta:
    test_pre_hook: ...
    test_post_hook:
      always: ...
      on_pass: ...
      on_fail: ...
```

Each hook key accepts dbt-native hook payload shapes:

- SQL string
- hook dict with `sql` and optional `transaction`
- list of strings and hook dicts

Resolution is normalized into a hook list before execution so the materialization
can reuse dbt’s existing hook runner behavior.

## Constraint Macros

Public constraint and rollback wrappers live in
[constraints.sql](macros/test_hooks/constraints.sql). Shared inference helpers
live under [constraints/](macros/test_hooks/constraints), adapter
implementations live in adapter-specific files, and Snowflake rollback helpers
live under [rollback/](macros/test_hooks/rollback).

Public macros:

- `primary_key`
- `create_unique`
- `create_not_null`
- `create_check`
- `foreign_key`

The public macros dispatch by adapter. DuckDB and Snowflake have separate
implementations.

```mermaid
flowchart TD
  A["post-test hook string"] --> B["public constraint macro"]
  B --> C["adapter.dispatch(...)"]
  C --> D["duckdb implementation"]
  C --> E["snowflake implementation"]
```

### DuckDB

DuckDB support is limited by what DuckDB can change through `ALTER TABLE`:

- PK: implemented with `ALTER TABLE ... ADD PRIMARY KEY`
- UNIQUE: implemented with `CREATE UNIQUE INDEX`
- NOT NULL: implemented with `ALTER TABLE ... ALTER COLUMN ... SET NOT NULL`
- CHECK: validates existing rows, then skips persistent constraint creation
  because DuckDB cannot add CHECK constraints via `ALTER TABLE`
- FK: logged and skipped because DuckDB does not support adding FKs via
  `ALTER TABLE`

### Snowflake

Snowflake uses `ALTER TABLE ... ADD CONSTRAINT ...` for PK, UK, CHECK, and FK,
and `MODIFY COLUMN ... SET NOT NULL` for not-null changes.

The PK, UK, and FK helpers accept `rely=` and append `RELY` when requested.

Snowflake also carries a separate explicit backup/restore path for model
rollback flows. The public helpers are adapter-neutral, but the current
implementation is Snowflake-only and uses clone/swap semantics underneath.

```mermaid
flowchart LR
  A["post_hook_on_pass"] --> B["Snowflake constraint macro"]
  B --> C{"rely=true?"}
  C -->|yes| D["ADD CONSTRAINT ... RELY"]
  C -->|no| E["ADD CONSTRAINT ..."]
```

The current Snowflake test fixture uses:

- pass-path constraints with `rely=true`
- a fail-path unique constraint with no `rely` so metadata can distinguish the
  two cases

## Composite Data Test

The `data_test_hooks.composite` generic test lets one dbt test summarize
multiple tests. It exists for cases where a validation gate should produce one
test result and one hook outcome instead of several independent dbt tests.

Supported child forms:

- dbt standard generic tests: `not_null`, `unique`, `accepted_values`, and
  `relationships`
- inline `query` tests that return failing rows

The query form accepts the SQL statement directly:

```yaml
- query: |
    select *
    from {{ ref('orders').render() }}
    where amount < 0
```

Query children are plain dbt-rendered SQL. Use normal relation references such
as `ref(...).render()` instead of package-specific placeholders.

The package does not dynamically execute arbitrary child generic test macros.
dbt generic test compilation uses a limited macro namespace based on parse-time
dependencies. Child tests listed as YAML data are not automatically available as
callable macros, and dynamic `adapter.dispatch(...)` macro names are not a
stable parser path. The bounded implementation keeps composite tests predictable
and gives project-specific tests the inline `query` escape hatch.

## Test Strategy

The repository keeps all tests under top-level `tests/`:

- `tests/integration/`: pytest runners and assertions
- `tests/fixtures/project/`: dbt fixture project used by those runners

The root package sets `test-paths: []`; data-test fixtures live in the copied
fixture project instead of an empty placeholder directory.

```mermaid
flowchart TD
  A["pytest test file"] --> B["tests/conftest.py"]
  B --> C["copy tests/fixtures/project to temp dir"]
  C --> D["write temp dbt profile"]
  D --> E["run dbt CLI commands"]
  E --> F["assert dbt output or warehouse state"]
```

DuckDB is the default local path.

Snowflake coverage is implemented as a gated pytest integration test:

- skipped when Snowflake credentials are absent
- executes real dbt runs when credentials are present
- verifies metadata for PK/UK/FK/not-null plus `RELY` vs non-`RELY`
- verifies explicit Snowflake backup/restore helpers against a live account

## Known Limitations

- The recommended setup uses a root-project `test` materialization shim that
  delegates to this package
- Attached-model relation inference is context-dependent; some singular test
  hook contexts still require explicit `relation=`
- Composite tests do not support arbitrary nested generic tests. Use supported
  child tests or inline `query` tests.
- DuckDB cannot add foreign keys through `ALTER TABLE`, so FK creation is
  skipped there
- Snowflake execution is implemented but not locally verifiable without
  credentials

## Future Directions

The next natural expansion areas are:

- more adapter-dispatched constraint implementations
- additional adapter coverage beyond DuckDB and Snowflake
- additional composite child tests where the package can keep a bounded,
  testable contract
- clearer production guidance around Snowflake rollback choices, especially
  when to use clone/swap versus Time Travel restore

Those ideas are out of scope for the current implementation.
They would require stronger safety controls, clearer execution boundaries, and a
more constrained interface than the current SQL hook model.
