# Contributing

## Workflow

All changes should land through a pull request.

Recommended flow:

1. If you are an external contributor, fork the repository and create a feature branch in your fork.
2. If you are a maintainer or trusted collaborator, create a feature branch in this repository.
3. Make the change with tests and docs as needed.
4. Run the local DuckDB integration suite.
5. Open a pull request against `main`.

## Local Setup

This repository uses `uv` and Python 3.13.

```bash
uv sync --frozen
```

Optional but recommended:

```bash
uv run pre-commit run --all-files
```

For Snowflake testing, you can create a local `.env` file from the checked-in
example:

```bash
cp .env.example .env
```

## Required Local Validation

Run the DuckDB-backed integration suite before opening a PR:

```bash
uv run pytest tests/integration/test_baseline_behavior.py tests/integration/test_hooks.py tests/integration/test_constraints_and_wait.py -q
```

If you touch Snowflake-specific constraint behavior, also run:

```bash
uv run pytest tests/integration/test_snowflake_constraints.py -q
```

That test will skip when Snowflake credentials are not present.

## Snowflake Policy

Snowflake is not part of routine PR CI.

- GitHub does not expose repository secrets to untrusted fork PRs.
- This project may rely on Snowflake trial accounts, so routine CI should not
  burn credits on every change.
- Maintainers can run the Snowflake workflow manually when a change justifies it.

If you do have your own Snowflake trial account and want to validate locally,
populate `.env` or set these environment variables:

- `SNOWFLAKE_ACCOUNT`
- `SNOWFLAKE_USER`
- `SNOWFLAKE_PASSWORD`
- `SNOWFLAKE_DATABASE`
- `SNOWFLAKE_WAREHOUSE`
- `SNOWFLAKE_SCHEMA`

## Scope Expectations

Please keep changes aligned with the package design:

- package-managed hook config belongs under `config.meta.test_*`
- native hook payload shape should be preserved
- adapter-specific constraint logic should stay adapter-dispatched
- DuckDB should remain the default required validation path
- if you touch the materialization, diff it against dbt's upstream `test`
  materialization before changing control flow
- do not claim adapter support without adding or updating integration coverage

## Documentation

Update docs when behavior changes:

- user-facing behavior: `README.md`
- implementation details and diagrams: `ARCHITECTURE.md`

For user-visible changes that are not yet released, add a changie fragment under
`.changes/unreleased/`.

If you have `changie` installed locally:

```bash
changie new
```

If you do not, install it first:

```bash
brew install changie
```

## Releases

Maintainers should prepare releases through the `Prepare Release` GitHub Actions
workflow.

That workflow:

- runs `changie batch <version>`
- runs `changie merge`
- opens a release pull request with the generated `CHANGELOG.md` update

After that PR merges, tag the release from `main`:

```bash
git tag v0.1.0
git push origin v0.1.0
```

## Commits

Small, scoped commits are preferred over one large mixed commit.
