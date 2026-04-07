# dbt-data-test-hooks

[![CI](https://github.com/ian-andriot/dbt-data-test-hooks/actions/workflows/ci.yml/badge.svg)](https://github.com/ian-andriot/dbt-data-test-hooks/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/license/MIT)

`dbt-data-test-hooks` is a dbt package that overrides the default `test`
materialization to add dbt-style pre-hooks plus conditional post-hooks for data
tests.

```mermaid
flowchart LR
  A["dbt data test"] --> B["overridden test materialization"]
  B --> C["pre-hooks"]
  C --> D["dbt test SQL"]
  D --> E{"Pass / Fail"}
  E -->|Pass| F["always + pass hooks"]
  E -->|Fail| G["always + fail hooks"]

  classDef input fill:#e8f1ff,stroke:#2f5ea8,stroke-width:1px,color:#10233f;
  classDef core fill:#eef7ee,stroke:#2f7d4a,stroke-width:1px,color:#123222;
  classDef branch fill:#fff4e5,stroke:#b26b00,stroke-width:1px,color:#4a2a00;

  class A input;
  class B,C,D core;
  class E,F,G branch;
```

## Contents

- [What This Is For](#what-this-is-for)
- [Installation](#installation)
- [Quick Example](#quick-example)
- [Version Support](#version-support)
- [Current Limitations](#current-limitations)
- [Documentation](#documentation)
- [Alternative Activation (Deprecated)](#alternative-activation-deprecated)
- [Attribution](#attribution)
- [Roadmap](#roadmap)

## What This Is For

This package extends dbt data tests with hooks that run before the test, after
the test, or only on pass or fail.

- wait for prerequisite validation to complete before running a dependent test
- create constraints only after a test proves the data is safe
- run cleanup, audit, or orchestration SQL after a passing or failing test

dbt already has rich hook behavior for models. This package brings comparable
hook behavior to data tests by extending the built-in test materialization and
keeping the configuration on the test itself.

## Installation

See [Installation](docs/installation.md) for package install, project setup,
and the deprecated alternative behavior-flag path.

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
      "test_post_hook_on_pass": "{{ dbt_data_test_hooks.create_primary_key(['order_id'], relation=ref('orders')) }}"
    }
) }}

select *
from {{ ref('orders') }}
where order_id is null
```

## Version Support

- package version: `0.1.0`
- dbt Core: `>=1.9.0, <2.0.0`
- Python for local development in this repository: `3.13`

The current tested adapter story is:

- DuckDB: primary tested path
- Snowflake: implemented with gated validation

## Current Limitations

- The recommended activation path requires a small root-project materialization shim.
- Relation inference is not perfect, so some singular tests still need explicit `relation=`.
- DuckDB foreign-key creation is skipped because DuckDB does not support adding FKs through `ALTER TABLE`.
- Snowflake support is implemented, but routine CI does not run it by default because this project has been developed against trial-credit constraints.

## Documentation

For deeper docs, see:

- [Installation](docs/installation.md)
- [Usage](docs/usage.md)
- [Adapter Support](docs/adapters.md)
- [Testing](docs/testing.md)
- [Architecture](ARCHITECTURE.md)
- [Contributing](CONTRIBUTING.md)

## How This Approach Came About

This package stays close to dbt's upstream `test` materialization and adds hook
resolution on top of it. That shape matches how dbt adapters handle tests:

- most adapters rely on the default `test` materialization path
- Snowflake adds only a thin wrapper around the default flow
- preserving the upstream materialization shape makes the package easier to diff
  against future dbt changes

The implementation is centered on a materialization override plus a few
adapter-dispatched helper macros.

## Why Test-Scoped Hooks?

Model hooks and run-end hooks do not execute at the lifecycle boundary of an
individual data test.

This package is for cases where you want:

- hook behavior scoped to one test
- different actions for pass vs fail
- configuration close to the test definition itself
- adapter-dispatched post-test actions such as constraint creation

## Common Use Cases

- Add a primary key after a `not_null` or `unique` test passes.
- Wait for an upstream validation relation before running a dependent test.
- Write audit or cleanup SQL only when a specific test fails.
- Keep follow-up behavior on the test itself instead of in a separate job.

## Attribution

This package began as a fork of dbt's upstream default `test` materialization
and keeps that shape so upstream dbt changes are easier to diff and absorb over
time.

The current implementation was influenced by:

- dbt's default `test` materialization in the upstream adapter/global project code
- dbt's Snowflake adapter wrapper around the default test materialization
- the general constraint-automation direction demonstrated by `dbt_constraints`

This package adapts those ideas into a test-hook-driven package focused on
extending dbt data tests.

## Roadmap

Likely next steps:

- additional adapter support beyond DuckDB and Snowflake
- deeper adapter-specific constraint implementations where semantics are strong enough to support
- broader orchestration primitives beyond the current narrow wait hook
- richer validation guidance for cost-sensitive warehouses

Ideas I am treating as exploratory and outside the current package contract:

- blue/green deployment-oriented post-test actions
- model reversion or rollback-oriented post-test actions

Those deployment-oriented ideas are interesting, but they would need much
stronger guardrails than the current SQL hook model.
