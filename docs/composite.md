# Composite Data Tests

`data_test_hooks.composite` runs multiple checks as one dbt data test. Use it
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
              - dbt_utils.expression_is_true:
                  expression: "order_total >= 0"
              - query:
                  name: valid_discount
                  sql: |
                    select *
                    from __model__
                    where discount_amount < 0
          config:
            meta:
              test_post_hook:
                on_fail: "{{ data_test_hooks.restore_relation_from_time_travel(relation=ref('mart_orders')) }}"
```

The composite test returns one failure-summary row per failed child test. Put
`config:` on the composite test itself, not on child tests.

## Supported Child Checks

The convenience resolver supports dbt's built-in generic tests:

- `not_null`
- `unique`
- `accepted_values`
- `relationships`

Package tests can use qualified names when this package has explicit support
for them. Current support includes:

- `dbt_utils.expression_is_true`

Use `query` for project-specific checks that do not need to be reusable generic
tests.

## Inline Query Checks

`query` is the escape hatch for checks that are easier to write directly in
SQL. The query must return failing rows:

```yaml
- query:
    name: positive_amount
    sql: |
      select *
      from __model__
      where amount < 0
```

Composite replaces `__model__` with the relation under test.

For column-level composites, `__column_name__` is also available:

```yaml
models:
  - name: mart_orders
    columns:
      - name: order_id
        data_tests:
          - data_test_hooks.composite:
              arguments:
                tests:
                  - not_null
                  - unique
                  - query:
                      name: positive_order_id
                      sql: |
                        select *
                        from __model__
                        where __column_name__ <= 0
```

The `query` string is not an arbitrary Jinja rendering surface. Use the
placeholders above instead of `{{ model }}` or `{{ column_name }}`. dbt may
render generic test arguments before this package sees them, so the stable
package contract is the placeholder syntax.

## When Not To Use Composite

Use a singular test instead when the validation is naturally one SQL statement
or needs full Jinja/dbt context.

Do not use composite to dynamically run arbitrary generic test macros. dbt
generic test compilation uses parse-time macro dependency tracking, and child
tests listed as YAML data are not automatically exposed as callable macros.
