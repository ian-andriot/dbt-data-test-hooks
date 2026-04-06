# Changelog Fragments

Add a small changelog fragment in `.changes/` for user-visible changes that have
not yet been released.

Suggested naming:

- `feature-short-description.md`
- `fix-short-description.md`
- `docs-short-description.md`

Each fragment should be short and written from the user's perspective.

Example:

```md
- Add Snowflake `RELY` support for pass-path constraint hooks.
```

Fragments can be rolled into `CHANGELOG.md` when cutting a release.
