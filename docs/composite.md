# Composite Data Tests

`data_test_hooks.composite` runs multiple tests as one dbt data test. Use it
when one validation gate should produce one dbt test result and one hook
outcome.

## Example

```yaml
models:
  - name: mart_orders
    data_tests:
      - data_test_hooks.composite:
          arguments:
            tests:
              - not_null:
                  arguments:
                    column_name: order_id
              - unique:
                  arguments:
                    column_name: order_id
              - accepted_values:
                  arguments:
                    column_name: status
                    values: ["placed", "shipped", "returned"]
              - query: |
                  select *
                  from {{ ref('mart_orders').render() }}
                  where discount_amount < 0
          config:
            meta:
              test_post_hook:
                on_fail: "{{ data_test_hooks.restore_relation_from_time_travel(relation=ref('mart_orders')) }}"
```

The composite test returns one failure-summary row per failed child test. Put
`config:` on the composite test itself, not on child tests.

## Supported Child Tests

Child tests use normal dbt generic test names without the `test_` macro prefix.
The stable resolver supports dbt's built-in generic tests:

- `not_null`
- `unique`
- `accepted_values`
- `relationships`

Resolution order is:

- a directly exposed `test_<name>` macro in the composite test context
- dbt's built-in dispatched implementations for `not_null`, `unique`, `accepted_values`, and `relationships`

Package-qualified child tests such as `dbt_utils.expression_is_true` are not a
supported contract today. The issue is dbt dependency registration, not the YAML
shape. In a normal generic test, dbt sees `dbt_utils.expression_is_true` as the
test being compiled and registers `test_expression_is_true` as a macro
dependency. Inside `data_test_hooks.composite`, that same entry is just data
inside the `tests:` argument, so dbt does not guarantee the third-party test
macro is available when the composite test renders. Use a `query` child or a
singular test for third-party generic test logic.

Use `query` for one-off SQL checks that do not need to be reusable generic
tests.

## Inline Query Tests

`query` is the escape hatch for tests that are easier to write directly in
SQL. The query must return failing rows:

```yaml
- query: |
    select *
    from {{ ref('mart_orders').render() }}
    where amount < 0
```

Prefer normal dbt relation references such as `ref(...).render()` when the
query targets a known model. That keeps the query as ordinary dbt SQL instead
of relying on package-specific templating.

The `query` string should be treated as SQL that dbt renders before this
package wraps it. Avoid calling third-party generic test macros from `query`;
dbt may not register those macros as dependencies for the composite test node.

## When Not To Use Composite

Use a singular test instead when the validation is naturally one SQL statement
or needs full Jinja/dbt context.

Use a singular test instead when you need a third-party generic test macro, a
custom package resolver, or full Jinja/dbt context.
