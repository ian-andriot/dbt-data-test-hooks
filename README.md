# dbt-data-test-hooks

[![CI](https://github.com/ian-andriot/dbt-data-test-hooks/actions/workflows/ci.yml/badge.svg)](https://github.com/ian-andriot/dbt-data-test-hooks/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/license/MIT)

`dbt-data-test-hooks` is a dbt package that overrides the default `test`
materialization to add dbt-style pre-hooks plus conditional post-hooks for data
tests.

## What This Is For

This package is for teams that want data tests to do more than only report pass
or fail. In practice, data tests often become decision points for operational
follow-up:

- wait for prerequisite validation to complete before running a dependent test
- create constraints only after a test proves the data is safe
- run cleanup, audit, or orchestration SQL after a passing or failing test

dbt already has rich hook behavior for models, but data tests do not expose the
same kind of lifecycle extension point in a package-friendly way. This package
fills that gap by extending the default test materialization rather than asking
users to build a separate test runner pattern outside dbt.

## How This Approach Came About

The implementation started from a simple constraint: preserve dbt's native test
behavior first, then add test hooks with the smallest possible semantic change.

Instead of replacing dbt's test flow with a custom framework, this package
forks the upstream default `test` materialization and layers hook resolution on
top of it. That approach came out of inspecting dbt's own adapter behavior:

- most adapters rely on the default `test` materialization path
- Snowflake adds only a thin wrapper around the default flow
- preserving the upstream materialization shape makes the package easier to diff
  against future dbt changes

That is why the package is centered on a materialization override plus
adapter-dispatched helper macros, rather than a separate macro API that
reimplements test execution from scratch.

## Features

- Preserves dbt's default test behavior for singular and generic tests
- Adds namespaced test hook configs under `config.meta.dbt_data_test_hooks`
- Ships a narrow wait pre-hook macro for test orchestration
- Ships primitive constraint post-hook macros with DuckDB and Snowflake support

```mermaid
flowchart LR
  A["dbt data test"] --> B["overridden test materialization"]
  B --> C["meta.dbt_data_test_hooks pre_hook"]
  C --> D["default test SQL flow"]
  D --> E{"pass or fail"}
  E -->|pass| F["post_hook + post_hook_on_pass"]
  E -->|fail| G["post_hook + post_hook_on_fail"]
```

## Attribution

This package began as a fork of dbt's upstream default `test` materialization
and intentionally keeps that shape so upstream dbt changes are easier to diff
and absorb over time.

The current implementation was influenced by:

- dbt's default `test` materialization in the upstream adapter/global project code
- dbt's Snowflake adapter wrapper around the default test materialization
- the general constraint-automation direction demonstrated by `dbt_constraints`

This package does not attempt to reproduce those projects wholesale. It adapts
those ideas into a test-hook-driven package focused on extending dbt data tests.

## Common Use Cases

- Create primary key, unique, foreign key, or not-null constraints only after a test passes.
- Wait for an upstream validation step before running a dependent test.
- Write audit, cleanup, or orchestration SQL only on failure.
- Preserve a test-local lifecycle instead of pushing all logic into global orchestration.

## Why Not Just Use Global Operations?

Global post-run operations are coarse-grained. They can react to the overall run,
but they do not naturally sit at the lifecycle boundary of one specific data
test.

This package is useful when you want:

- hook behavior scoped to one test
- different actions for pass vs fail
- configuration close to the test definition itself
- adapter-dispatched post-test actions such as constraint creation

## Before / After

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
      "dbt_data_test_hooks": {
        "post_hook_on_pass": "{{ dbt_data_test_hooks.create_primary_key(['order_id'], relation=ref('orders')) }}"
      }
    }
) }}

select *
from {{ ref('orders') }}
where order_id is null
```

## Installation

1. Add the package to your project:

```yaml
packages:
  - package: ian-andriot/dbt_data_test_hooks
    version: 0.1.0
```

2. Install dependencies:

```bash
dbt deps
```

For local Snowflake testing, copy the example environment file:

```bash
cp .env.example .env
```

## Activation

3. Configure dbt so the `dbt` namespace resolves this package before the built-in
macros, and allow the installed package to override the built-in `test`
materialization:

```yaml
dispatch:
  - macro_namespace: dbt
    search_order: ["dbt_data_test_hooks", "dbt"]

flags:
  require_explicit_package_overrides_for_builtin_materializations: false
```

## How It Works After Installation

Once installed and activated, this package globally overrides dbt's built-in
`test` materialization for data tests.

That means:

- singular tests run through this package automatically
- generic tests run through this package automatically
- the override applies without rewriting individual tests to call a new macro
- package-managed hook behavior is configured under `config.meta.dbt_data_test_hooks`

## Version Support

- package version: `0.1.0`
- dbt Core: `>=1.9.0, <2.0.0`
- Python for local development in this repository: `3.13`

The current tested adapter story is:

- DuckDB: primary tested path
- Snowflake: implemented with gated validation

## Documentation

For deeper docs, see:

- [Usage](docs/usage.md)
- [Adapter Support](docs/adapters.md)
- [Testing](docs/testing.md)
- [Architecture](ARCHITECTURE.md)
- [Contributing](CONTRIBUTING.md)

## Current Limitations

- Built-in materialization override currently depends on `require_explicit_package_overrides_for_builtin_materializations: false`.
- Attached-model relation inference is context-dependent, so some singular test hooks still need explicit `relation=`.
- DuckDB foreign-key creation is intentionally skipped because DuckDB does not support adding FKs through `ALTER TABLE`.
- Snowflake support is implemented, but routine CI does not execute it by default to avoid burning trial-account credits.

## Roadmap

Possible future directions for the package include:

- additional adapter support beyond DuckDB and Snowflake
- deeper adapter-specific constraint implementations where semantics are strong enough to support
- broader orchestration primitives beyond the current narrow wait hook
- richer validation guidance for cost-sensitive warehouses

Exploratory ideas, not part of the current package contract:

- blue/green deployment-oriented post-test actions
- model reversion or rollback-oriented post-test actions

Those deployment-oriented ideas would require much stronger guardrails than the
current SQL hook model and should be treated as a separate safety tier if they
are ever added.
