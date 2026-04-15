# dbt-data-test-hooks

[![CI](https://github.com/ian-andriot/dbt-data-test-hooks/actions/workflows/ci.yml/badge.svg)](https://github.com/ian-andriot/dbt-data-test-hooks/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/license/MIT)

`dbt-data-test-hooks` is a dbt package that overrides the default `test`
materialization to add dbt-style pre-hooks plus conditional post-hooks for data
tests.

dbt model hooks can run before or after a model, but they cannot react to
whether a specific data test passed or failed. This package moves that follow-up
behavior onto the test itself.

```mermaid
flowchart LR
  A["dbt data test"] --> B["overridden test materialization"]
  B --> C["pre-hooks"]
  C --> D["dbt test SQL"]
  D --> E{"Test status"}
  E -->|Pass| F["always + pass hooks"]
  E -->|Warn| G["always hooks"]
  E -->|Fail| H["always + fail hooks"]

  classDef input fill:#e8f1ff,stroke:#2f5ea8,stroke-width:1px,color:#10233f;
  classDef core fill:#eef7ee,stroke:#2f7d4a,stroke-width:1px,color:#123222;
  classDef branch fill:#fff4e5,stroke:#b26b00,stroke-width:1px,color:#4a2a00;

  class A input;
  class B,C,D core;
  class E,F,G,H branch;
```

## Contents

- [What This Is For](#what-this-is-for)
- [Quick Example](#quick-example)
- [Installation](#installation)
- [Common Use Cases](#common-use-cases)
- [Version and Adapter Support](#version-and-adapter-support)
- [Current Limitations](#current-limitations)
- [Production Caveats](#production-caveats)
- [How It Works](#how-it-works)
- [Documentation](#documentation)
- [AI Assistance](#ai-assistance)
- [Roadmap](#roadmap)

## What This Is For

This package extends dbt data tests with hooks that run before the test, after
the test, or only on pass or fail.

- create constraints only after a test proves the data is safe
- combine multiple generic validations into one test outcome
- restore a Snowflake table when a validation test fails
- run cleanup or audit SQL after a passing or failing test

dbt already has rich hook behavior for models. This package brings comparable
hook behavior to data tests by extending the built-in test materialization and
keeping the configuration on the test itself.

## Quick Example

Without this package, a standard data test only defines the validation query:

```sql
select *
from {{ ref('orders') }}
where order_id is null
```

With this package, the same test can also drive follow-up behavior:

```sql
{{ config(
    meta={
      "test_post_hook": {
        "on_pass": "{{ data_test_hooks.primary_key(['order_id']) }}"
      }
    }
) }}

select *
from {{ ref('orders') }}
where order_id is null
```

## Installation

See [Installation](docs/installation.md) for package install, project setup,
and the deprecated alternative behavior-flag path.

## Common Use Cases

- Add a primary key after a `not_null` or `unique` test passes.
- Restore a Snowflake table when a guarded validation test fails.
- Combine several generic tests into one validation gate.
- Write audit or cleanup SQL only when a specific test fails.
- Keep follow-up behavior on the test itself instead of in a separate job.

## Version and Adapter Support

- package version: `0.1.0`
- dbt Core: `>=1.10.0, <2.0.0`
- Python for local development in this repository: `3.13`
- tested in this repository:
  - `dbt-core==1.11.7`
  - `dbt-duckdb==1.10.1`
  - `dbt-snowflake==1.11.3`
- compatibility CI: dbt Core `1.10` and `1.11`

The current tested adapter story is:

- DuckDB: local test harness and development adapter
- Snowflake: primary warehouse target for constraint and rollback behavior

| Adapter | Conditional Hooks | Constraint Helpers | Restore Helpers | Validation |
|---|---|---|---|---|
| DuckDB | Yes | PK, UNIQUE, NOT NULL, CHECK validation | No | Local CI |
| Snowflake | Yes | PK, UNIQUE, NOT NULL, CHECK, FK, `RELY` | Backup/restore and Time Travel | Manual/scheduled |
| Other adapters | No | No | No | Runtime fail-fast CI with Postgres |

## Current Limitations

- The recommended setup uses a small root-project materialization shim.
- dbt Core 1.9 is not supported because this package uses the modern
  `arguments:` property for generic data tests.
- Relation inference is not perfect, so some singular tests still need explicit `relation=`.
- Composite tests support dbt's standard generic tests and inline `query` tests. They do not dynamically execute arbitrary generic test macros.
- DuckDB foreign-key creation is skipped because DuckDB does not support adding FKs through `alter table`.
- Snowflake support is implemented, but routine CI does not run it by default because it requires a live warehouse.
- Rollback helpers are Snowflake-only today, table-only, and meant for explicit deployment rollback flows.
- Time Travel restore is Snowflake-only and only works for existing tables whose schemas still match the historical rows being restored.
- Fusion readiness currently means parse compatibility, not runtime validation.
- Constraint helpers are idempotent for the generated or explicitly supplied constraint names where the adapter exposes enough behavior to skip existing state.

## Production Caveats

- This package overrides dbt's built-in `test` materialization, so every dbt upgrade should include a diff against the upstream materialization.
- Generic test inference is strongest for model-attached and source-attached column tests. Singular tests and unusual custom test contexts should pass `relation=` and `columns=` explicitly.
- If a validation depends on multiple tests, use a singular test for fully custom SQL or `data_test_hooks.composite` when the validation can be expressed as supported generic tests plus inline `query` tests.
- Unsupported adapters should be treated as unsupported, not as "maybe works." This package validates DuckDB for local coverage and Snowflake for warehouse behavior.
- Rollback hooks should live on explicit fail paths. Do not put restore helpers in unconditional hooks unless the whole job is designed around that side effect.
- Even with idempotent constraint helpers, treat constraint creation as deployment behavior. Running those hooks in every local test invocation can still be noisy and adapter-specific.

## How It Works

This package stays close to dbt's upstream `test` materialization and adds hook
resolution on top of it. That shape matches how dbt adapters handle tests:

- most adapters rely on the default `test` materialization path
- Snowflake adds only a thin wrapper around the default flow
- preserving the upstream materialization shape makes the package easier to diff
  against future dbt changes

The implementation is centered on a materialization override plus
adapter-dispatched helper macros.

Upstream references:

- dbt's default `test` materialization in the upstream adapter/global project code
- dbt's Snowflake adapter wrapper around the default test materialization
- the general constraint-automation direction demonstrated by `dbt_constraints`

## Documentation

Start here based on what you are trying to do:

- [Installation](docs/installation.md)
- [Usage](docs/usage.md) for hook config shapes, constraint helpers, and model-hook examples
- [Composite Data Tests](docs/composite.md) for combining several validations into one dbt test result
- [Adapter Support](docs/adapters.md) for the tested feature matrix and warehouse-specific caveats
- [Snowflake Rollback](docs/snowflake-rollback.md) for clone/swap and Time Travel restore patterns
- [Testing](docs/testing.md) for local, compatibility, and optional Snowflake validation
- [Architecture](ARCHITECTURE.md) for the materialization override and macro layout
- [Contributing](CONTRIBUTING.md) for contribution workflow

## AI Assistance

AI tools assisted with parts of this project, including implementation and documentation. The maintainer directed the design, reviewed the code, and is responsible for the released package.

## Roadmap

Likely next steps:

- additional adapter support beyond DuckDB and Snowflake
- deeper adapter-specific constraint implementations where semantics are strong enough to support
- more composite child tests when there is a clear dbt-native contract
- clearer production guidance for Snowflake rollback patterns and cost-sensitive warehouses
