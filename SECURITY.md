# Security Policy

## Reporting a Vulnerability

If you believe you have found a security issue in this repository, please do not
open a public issue with exploit details.

Instead:

- contact the maintainer privately through GitHub
- include the affected version, impact, and reproduction details

## Scope

This repository is a dbt package and test harness. Relevant reports include:

- hook or helper macros that allow unsafe SQL execution beyond the package's
  documented contract
- secret handling issues in local `.env` guidance or GitHub Actions workflows
- workflow configuration that could expose warehouse credentials
- examples or docs that encourage destructive SQL in hooks without making the
  risk clear

Out of scope:

- vulnerabilities in upstream dependencies that are already tracked elsewhere
- security issues in external warehouses or dbt itself unless this package
  introduces the insecure usage pattern

## Notes For This Repository

- Hook SQL is user-provided SQL. Review examples and custom macros with the same
  care you would use for any warehouse DDL or DML.
- Snowflake validation is secret-backed and should stay opt-in. It is not
  required for every pull request.
- Local credential handling for tests should stay in `.env` or environment
  variables and must never be committed.
