# Semantic Model Guide

Reference for the `fabric-analytics` skill: DirectLake, star schema, DAX.

## DirectLake

Gold Lakehouse Delta tables -> DirectLake semantic model -> Power BI reports (no import).
Requires Delta tables, star schema, supported column types and regular OPTIMIZE.

| Delta type | Semantic model type |
|------------|---------------------|
| `string` | `string` |
| `int` / `bigint` | `int64` |
| `decimal` / `double` | `decimal` / `double` |
| `boolean` | `boolean` |
| `date` / `timestamp` | `dateTime` |

## Star Schema Rules

- Facts hold keys and measures only; dimensions are denormalized (no snowflake).
- Integer surrogate keys; a date dimension with continuous dates (needed for time intelligence).
- Relationships: Many-to-One fact -> dimension (e.g. `fact_sales.product_key -> dim_product.product_key`);
  Many-to-Many only through a bridge table. Cross-filter Single by default; Both only when required.

## DAX Measures

```dax
Total Sales = SUM(fact_sales[amount])
Order Count = COUNTROWS(fact_sales)
Avg Order Value = DIVIDE([Total Sales], [Order Count], 0)
Sales YTD = TOTALYTD([Total Sales], 'dim_date'[date])
Sales Previous Year = CALCULATE([Total Sales], SAMEPERIODLASTYEAR('dim_date'[date]))
YoY Growth % = DIVIDE([Total Sales] - [Sales Previous Year], [Sales Previous Year], 0)
3-Month Moving Average =
    AVERAGEX(DATESINPERIOD('dim_date'[date], MAX('dim_date'[date]), -3, MONTH), [Total Sales])
Product Rank = RANKX(ALL(dim_product), [Total Sales], , DESC, Dense)
```

## Refresh

- OPTIMIZE Delta tables daily; refresh the model after the pipeline load (API or pipeline activity).
- Use incremental refresh for large facts; re-test DAX queries after schema changes.
