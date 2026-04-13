# Testing

## Layout

The test layout is organized under top-level `tests/`:

- `tests/integration/`: pytest integration runners and assertions
- `tests/fixtures/project/`: dbt fixture project used by the integration suite
- `tests/package/`: reserved package dbt test path for the root project

## Local DuckDB Validation

Run the local DuckDB suite with:

```bash
uv run pytest tests/integration/test_baseline_behavior.py tests/integration/test_hooks.py tests/integration/test_constraints.py -q
```

## Local Snowflake Validation

Copy the example environment file:

```bash
cp .env.example .env
```

Then populate:

- `SNOWFLAKE_ACCOUNT`
- `SNOWFLAKE_USER`
- `SNOWFLAKE_PASSWORD`
- `SNOWFLAKE_DATABASE`
- `SNOWFLAKE_WAREHOUSE`
- `SNOWFLAKE_SCHEMA`

Run the gated Snowflake suite with:

```bash
uv run pytest tests/integration/test_snowflake_constraints.py -q
```

The Snowflake suite skips automatically unless these variables are available
through your shell environment or local `.env` file.

## Unsupported Adapter Validation

The unsupported-adapter regression runs against Postgres in CI. It installs
`dbt-postgres`, builds the fixture project, and asserts unsupported constraint
helpers fail with a clear compiler error.

Run it locally only when a Postgres test database is available:

```bash
POSTGRES_HOST=localhost \
POSTGRES_PORT=5432 \
POSTGRES_USER=postgres \
POSTGRES_PASSWORD=postgres \
POSTGRES_DATABASE=data_test_hooks \
POSTGRES_SCHEMA=public \
uv run pytest tests/integration/test_unsupported_adapters.py -q
```

## CI Overview

Current repository automation:

- `ci.yml`: DuckDB integration on PRs and pushes
- `compatibility.yml`: dbt-core compatibility matrix, Fusion parse-readiness,
  and unsupported-adapter runtime fallback checks
- `pre-commit.yml`: repository hygiene checks
- `changelog-fragment.yml`: requires a `.changes/` fragment for non-docs PRs
- `links.yml`: Markdown link checking
- `snowflake.yml`: maintainer-triggered or scheduled Snowflake validation

Routine GitHub PR CI runs DuckDB and compatibility checks. Snowflake validation
lives in a separate workflow so trial-account credits are not consumed on every
pull request.

The Fusion job is parse-only and non-blocking while the public Fusion interface
is still beta. If it starts catching real package regressions consistently,
make that job required before tagging a release.

## Production Caveats

- The local DuckDB suite is the required baseline, but it does not stand in for Snowflake semantics around `RELY`, clone-based rollback, or foreign keys.
- Singular tests that rely on implicit relation or column inference need extra scrutiny. When in doubt, pass `relation=` and `columns=` explicitly.
- Composite tests are covered for standard generic children, supported package
  children, and inline `query` checks. Add explicit tests before widening the
  supported child-test set.
- Fusion CI is a readiness check for package parsing, not proof that every hook
  path executes under Fusion.
