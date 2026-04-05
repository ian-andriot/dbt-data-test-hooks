# dbt-data-test-hooks

`dbt-data-test-hooks` is a dbt package that overrides the default `test`
materialization to add dbt-style pre-hooks plus conditional post-hooks for data
tests.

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

## Installation

Add the package to your project:

```yaml
packages:
  - git: "https://github.com/your-org/dbt-data-test-hooks.git"
```

Then install dependencies:

```bash
dbt deps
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

This repository currently targets:

- DuckDB as the primary integration-test adapter
- Snowflake for first-cycle adapter-dispatched constraint support

DuckDB is fully exercised in the local integration suite. Snowflake coverage is
implemented as a gated integration test and is intended for maintainer-triggered
or scheduled validation when Snowflake credentials are provided.

For implementation details, see [ARCHITECTURE.md](/Users/ianandriot/Desktop/Projects/dbt-data-test-hooks/ARCHITECTURE.md).
For contribution policy, see [CONTRIBUTING.md](/Users/ianandriot/Desktop/Projects/dbt-data-test-hooks/CONTRIBUTING.md).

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

The Snowflake suite skips automatically unless these environment variables are
set: `SNOWFLAKE_ACCOUNT`, `SNOWFLAKE_USER`, `SNOWFLAKE_PASSWORD`,
`SNOWFLAKE_DATABASE`, `SNOWFLAKE_WAREHOUSE`, and `SNOWFLAKE_SCHEMA`.

Routine GitHub PR CI runs DuckDB only. Snowflake validation lives in a separate
workflow so trial-account credits are not consumed on every pull request.
