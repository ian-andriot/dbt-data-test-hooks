# Security Policy

## Reporting a Vulnerability

If you believe you have found a security issue in this repository, please do not
open a public issue with exploit details.

Instead:

- contact the maintainer privately through GitHub
- include the affected version, impact, and reproduction details

The goal is to acknowledge reports quickly, confirm impact, and coordinate a fix
before public disclosure where appropriate.

## Scope

This repository is a dbt package and test harness. Relevant reports include:

- unsafe execution paths introduced by macros or workflows
- secret handling issues in local or CI testing guidance
- workflow configuration that could expose credentials unintentionally

Out-of-scope items generally include:

- vulnerabilities in upstream dependencies that are already tracked elsewhere
- security issues in external warehouses or dbt itself unless this package
  introduces the insecure usage pattern
