## Summary

- Describe the change.

## Validation

- [ ] Ran `uv run pytest -m "not snowflake and not postgres" -q`
- [ ] Ran `uv run pytest tests/integration/test_snowflake_behavior.py -q` if Snowflake behavior changed
- [ ] Ran `uv run pre-commit run --all-files`

## Scope

- Affected adapters:
  - [ ] DuckDB
  - [ ] Snowflake
  - [ ] Docs only
  - [ ] CI / repo automation only

## Docs

- [ ] Updated `README.md`
- [ ] Updated `ARCHITECTURE.md` if implementation details changed
- [ ] Added a `.changes/unreleased/*.yaml` fragment for user-visible changes, or applied the `Skip Changelog` label
