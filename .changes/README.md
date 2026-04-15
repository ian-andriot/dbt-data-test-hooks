# Changelog Fragments

This repository uses [`changie`](https://changie.dev/) for unreleased changelog
fragments.

Fragments live under `.changes/unreleased/` as YAML files.

Recommended local flow:

```bash
changie new
```

If you do not have `changie` installed locally yet, install it with Homebrew:

```bash
brew install changie
```

Minimal fragment shape:

```yaml
kind: changed
body: Add support for a new test hook behavior.
time: 2026-04-06T00:00:00-04:00
```

Supported `kind` values in this repository:

- `added`
- `changed`
- `docs`
- `fixed`
- `removed`

Maintainers can batch and merge fragments into `CHANGELOG.md` with `changie`
when cutting a release.
