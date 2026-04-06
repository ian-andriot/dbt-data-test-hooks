## Summary

- Describe the change.

## Validation

- [ ] Ran `uv run pytest tests/integration/test_baseline_behavior.py tests/integration/test_hooks.py tests/integration/test_constraints_and_wait.py -q`
- [ ] Ran `uv run pytest tests/integration/test_snowflake_constraints.py -q` if Snowflake behavior changed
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
- [ ] Added a `.changes/` fragment for user-visible changes
