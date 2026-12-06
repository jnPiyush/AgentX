# PySpark Transformation Patterns

Reference for the `fabric-analytics` skill: medallion transforms on Delta.

## Bronze -> Silver: dedupe, cast, validate

```python
from pyspark.sql import functions as F
from pyspark.sql.window import Window

w = Window.partitionBy("customer_id").orderBy(F.col("ingestion_ts").desc())
silver_df = (
    raw_df
    .withColumn("rn", F.row_number().over(w)).filter("rn = 1").drop("rn")
    .withColumn("sale_date", F.to_date("sale_date_str", "yyyy-MM-dd"))
    .withColumn("amount", F.col("amount_str").cast("decimal(18,2)"))
    .filter(F.col("amount").isNotNull())
    .drop("sale_date_str", "amount_str")
)

checks = {
    "null_customer_id": F.col("customer_id").isNull(),
    "negative_amount": F.col("amount") < 0,
    "future_dates": F.col("sale_date") > F.current_date(),
}
failures = {name: silver_df.filter(cond).count() for name, cond in checks.items()}
if any(failures.values()):
    raise ValueError(f"silver.customers quality failures: {failures}")
```

## Silver -> Gold: SCD Type 2 dimension

Close changed current rows and insert new versions in one MERGE by staging changed rows twice
(once with a NULL merge key so they fall through to the insert branch).

```python
from delta.tables import DeltaTable

dim = DeltaTable.forName(spark, "gold.dim_customer")
current = dim.toDF().filter("is_current = true")
changed = (incoming_df.alias("s").join(current.alias("t"), "customer_id")
           .filter("t.name <> s.name OR t.email <> s.email").select("s.*"))
staged = (changed.withColumn("merge_key", F.lit(None).cast("int"))
          .unionByName(incoming_df.withColumn("merge_key", F.col("customer_id"))))

(dim.alias("t").merge(staged.alias("s"), "t.customer_id = s.merge_key AND t.is_current = true")
 .whenMatchedUpdate(condition="t.name <> s.name OR t.email <> s.email",
                    set={"is_current": "false", "end_date": "current_date()"})
 .whenNotMatchedInsert(values={"customer_id": "s.customer_id", "name": "s.name", "email": "s.email",
                               "is_current": "true", "start_date": "current_date()", "end_date": "null"})
 .execute())
```

Fact load: inner-join Silver rows to dimensions on business keys, select surrogate keys plus
measures, then `write.format("delta").mode("append").saveAsTable("gold.fact_sales")`.

## Optimization and Maintenance

```python
from pyspark.sql.functions import broadcast

enriched = fact_df.join(broadcast(dim_product), "product_key")  # dimension < 10 MB
df.write.format("delta").partitionBy("year", "month").saveAsTable("bronze.events")

dt = DeltaTable.forName(spark, "gold.fact_sales")
dt.optimize().executeZOrderBy("date_key", "product_key")  # compacts and co-locates
dt.vacuum(retentionHours=168)  # default 7-day retention
```
