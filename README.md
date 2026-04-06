# dbt-data-test-hooks

[![CI](https://github.com/your-org/dbt-data-test-hooks/actions/workflows/ci.yml/badge.svg)](https://github.com/your-org/dbt-data-test-hooks/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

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

That is why the package is centered on a materialization override plus adapter-
dispatched helper macros, rather than a separate macro API that reimplements
test execution from scratch.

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

Add the package to your project:

```yaml
packages:
  - package: your-org/dbt_data_test_hooks
    version: 0.1.0
```

Then install dependencies:

```bash
dbt deps
```

For local Snowflake testing, copy the example environment file:

```bash
cp .env.example .env
```

## Activation

Configure dbt so the `dbt` namespace resolves this package before the built-in
macros, and allow the installed package to override the built-in `test`
materialization:

```yaml
dispatch:
  - macro_namespace: dbt
    search_order: ["dbt_data_test_hooks", "dbt"]

flags:
  require_explicit_package_overrides_for_builtin_materializations: false
```

## Version Support

- package version: `0.1.0`
- dbt Core: `>=1.9.0, <2.0.0`
- Python for local development in this repository: `3.13`

The current tested adapter story is:

- DuckDB: primary tested path
- Snowflake: implemented with gated validation

## Hook Config Shape

All package-managed hook configs live under:

```yaml
config:
  meta:
    dbt_data_test_hooks: ...
```

Supported keys under `config.meta.dbt_data_test_hooks`:

- `pre_hook`
- `post_hook`
- `post_hook_on_pass`
- `post_hook_on_fail`

Each hook key accepts the same shapes as dbt’s native model hooks:

- a single SQL string
- a hook dict with `sql` and optional `transaction`
- a list combining strings and hook dicts

## Usage

Generic test example:

```yaml
models:
  - name: stg_orders
    columns:
      - name: order_id
        data_tests:
          - not_null:
              config:
                meta:
                  dbt_data_test_hooks:
                    pre_hook: "insert into audit_log(event) values ('before')"
                    post_hook: "insert into audit_log(event) values ('always')"
                    post_hook_on_pass: "insert into audit_log(event) values ('passed')"
```

Singular test example:

```sql
{{ config(
    meta={
      "dbt_data_test_hooks": {
        "pre_hook": [
          "insert into audit_log(event_name) values ('before')"
        ],
        "post_hook_on_fail": [
          "insert into audit_log(event_name) values ('failed')"
        ],
        "post_hook": [
          "insert into audit_log(event_name) values ('finished')"
        ]
      }
    }
) }}
```

## Built-In Macros

Wait for one or more test failure relations to exist before continuing:

```sql
{{ config(
    meta={
      "dbt_data_test_hooks": {
        "pre_hook": "{{ dbt_data_test_hooks.wait_for_tests_completion(['upstream_test']) }}"
      }
    }
) }}
```

Create constraints after a successful test:

```sql
{{ config(
    meta={
      "dbt_data_test_hooks": {
        "post_hook_on_pass": "{{ dbt_data_test_hooks.create_primary_key(['id'], relation=ref('my_model')) }}"
      }
    }
) }}
```

Available helper macros:

- `dbt_data_test_hooks.wait_for_tests_completion(...)`
- `dbt_data_test_hooks.create_primary_key(...)`
- `dbt_data_test_hooks.create_unique(...)`
- `dbt_data_test_hooks.create_not_null(...)`
- `dbt_data_test_hooks.create_foreign_key(...)`

Constraint helper defaults are intentionally narrow in v1:

- `relation=` defaults only when dbt exposes the attached model relation in the current hook context; otherwise pass it explicitly.
- `columns=` defaults to the current `column_name` when dbt exposes it, which is primarily useful for generic column tests.
- Snowflake-only `rely=` can be passed to PK, UK, and FK helpers.

## Adapter Support

| Adapter | Status | Notes |
|---|---|---|
| DuckDB | Tested | Primary local integration path |
| Snowflake | Implemented, gated validation | Constraint helpers and `rely=` support exist; live validation is maintainer-triggered |
| Other adapters | Not yet specialized | Default materialization flow may still work, but adapter-specific constraint macros are not implemented |

DuckDB is fully exercised in the local integration suite. Snowflake coverage is
implemented as a gated integration test and is intended for maintainer-triggered
or scheduled validation when Snowflake credentials are provided.

For implementation details, see [ARCHITECTURE.md](/Users/ianandriot/Desktop/Projects/dbt-data-test-hooks/ARCHITECTURE.md).
For contribution policy, see [CONTRIBUTING.md](/Users/ianandriot/Desktop/Projects/dbt-data-test-hooks/CONTRIBUTING.md).

## Repository Automation

The repository includes a pragmatic automation set:

- `ci.yml`: DuckDB integration on PRs and pushes
- `pre-commit.yml`: basic repository hygiene checks
- `dependency-review.yml`: PR dependency diff review
- `links.yml`: Markdown link checking
- `dependabot.yml`: weekly updates for GitHub Actions and Python dependencies

## Testing

The test layout is organized under top-level `tests/`:

- `tests/integration/`: pytest integration runners and assertions
- `tests/fixtures/project/`: dbt fixture project used by the integration suite

Run the local DuckDB suite with:

```bash
uv run pytest tests/integration/test_baseline_behavior.py tests/integration/test_hooks.py tests/integration/test_constraints_and_wait.py -q
```

Run the gated Snowflake constraint suite with:

```bash
uv run pytest tests/integration/test_snowflake_constraints.py -q
```

The Snowflake suite skips automatically unless these variables are available
through your shell environment or local `.env` file: `SNOWFLAKE_ACCOUNT`,
`SNOWFLAKE_USER`, `SNOWFLAKE_PASSWORD`, `SNOWFLAKE_DATABASE`,
`SNOWFLAKE_WAREHOUSE`, and `SNOWFLAKE_SCHEMA`.

Routine GitHub PR CI runs DuckDB only. Snowflake validation lives in a separate
workflow so trial-account credits are not consumed on every pull request.

## Current Limitations

- Built-in materialization override currently depends on `require_explicit_package_overrides_for_builtin_materializations: false`.
- Attached-model relation inference is context-dependent, so some singular test hooks still need explicit `relation=`.
- DuckDB foreign-key creation is intentionally skipped because DuckDB does not support adding FKs through `ALTER TABLE`.
- Snowflake support is implemented, but routine CI does not execute it by default to avoid burning trial-account credits.
