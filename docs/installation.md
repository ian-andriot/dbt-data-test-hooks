# Installation

## Install the Package

This package supports dbt Core `>=1.10.0, <2.0.0`. dbt Core 1.9 is not
supported because the package uses the modern `arguments:` property for generic
data tests.

Add the package to your project from GitHub:

```yaml
packages:
  - git: https://github.com/ian-andriot/dbt-data-test-hooks.git
    revision: v0.1.0
```

After the package is available on dbt Hub, the dbt Hub coordinate can be used
instead:

```yaml
packages:
  - package: ian-andriot/dbt-data-test-hooks
    version: 0.1.0
```

Install dependencies:

```bash
dbt deps
```

For local Snowflake testing, you can also copy the example environment file:

```bash
cp .env.example .env
```

## Project Setup

Add a root-project materialization shim so your project explicitly opts into
this package's `test` materialization:

```sql
-- macros/materializations/tests/test.sql
{% materialization test, default %}
  {{ return(data_test_hooks.materialization_test_default()) }}
{% endmaterialization %}

{% materialization test, adapter='snowflake' %}
  {{ return(data_test_hooks.materialization_test_snowflake()) }}
{% endmaterialization %}
```

Once installed, this package globally overrides dbt's built-in `test`
materialization for data tests.

- singular tests run through this package automatically
- generic tests run through this package automatically
- the override applies without rewriting individual tests to call a new macro
- package-managed hook behavior is configured under `config.meta.test_*`

## Alternative Setup (Deprecated)

dbt Core still supports the older behavior-flag path for package overrides of
built-in materializations:

```yaml
flags:
  require_explicit_package_overrides_for_builtin_materializations: false

dispatch:
  - macro_namespace: dbt
    search_order: ["data_test_hooks", "dbt"]
```

That path is deprecated in favor of the explicit root-project shim shown above.
See dbt's behavior-change docs:
[Package override for built-in materialization](https://docs.getdbt.com/reference/global-configs/behavior-changes?version=1.12#package-override-for-built-in-materialization)
