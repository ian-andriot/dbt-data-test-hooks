# Testing

## Layout

The test layout is organized under top-level `tests/`:

- `tests/integration/`: pytest integration runners and assertions
- `tests/fixtures/project/`: dbt fixture project used by the integration suite
- `tests/package/`: reserved package dbt test path for the root project

## Local DuckDB Validation

Run the local DuckDB suite with:

```bash
uv run pytest tests/integration/test_baseline_behavior.py tests/integration/test_hooks.py tests/integration/test_constraints_and_wait.py -q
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

## CI Overview

Current repository automation:

- `ci.yml`: DuckDB integration on PRs and pushes
- `pre-commit.yml`: repository hygiene checks
- `changelog-fragment.yml`: requires a `.changes/` fragment for non-docs PRs
- `links.yml`: Markdown link checking
- `snowflake.yml`: maintainer-triggered or scheduled Snowflake validation

Routine GitHub PR CI runs DuckDB only. Snowflake validation lives in a separate
workflow so trial-account credits are not consumed on every pull request.

## Production Caveats

- The local DuckDB suite is the required baseline, but it does not stand in for Snowflake semantics around `RELY`, clone-based rollback, or foreign keys.
- `wait_for_tests(...)` is only validated on DuckDB.
- Singular tests that rely on implicit relation or column inference need extra scrutiny. When in doubt, pass `relation=` and `columns=` explicitly.
