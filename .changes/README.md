# Changelog Fragments

This repository uses [`changie`](https://changie.dev/) for unreleased changelog
fragments. The flow follows the same shape dbt-labs uses: PRs add YAML
fragments under `.changes/unreleased/`, and release maintainers batch and merge
those fragments into `CHANGELOG.md`.

Fragments live under `.changes/unreleased/` as YAML files.

Recommended local flow:

```bash
changie new
```

Almost every user-visible code change should add one changelog fragment. If a
PR does not need release notes, apply the `Skip Changelog` label so the
changelog-fragment workflow can skip it.

If you do not have `changie` installed locally yet, install it with Homebrew:

```bash
brew install changie
```

Minimal fragment shape:

```yaml
kind: Features
body: Add support for a new test hook behavior.
time: 2026-04-06T00:00:00-04:00
```

Supported `kind` values in this repository:

- `Features`
- `Fixes`
- `Under the Hood`
- `Dependencies`
- `Security`
- `Docs`

Maintainers can batch and merge fragments into `CHANGELOG.md` with `changie`
when cutting a release.

For this package's current release flow:

```bash
changie batch 0.1.0
changie merge
```

`CHANGELOG.md` is generated from `.changes/header.tpl.md` plus the batched
version files. Do not edit `CHANGELOG.md` directly; edit the relevant file under
`.changes/` and run `changie merge`.
