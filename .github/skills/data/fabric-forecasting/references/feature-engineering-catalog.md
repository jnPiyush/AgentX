# Feature Engineering Catalog

Reference for the `fabric-forecasting` skill (NB04 Features). Every feature uses past data only.

| Grain | Lags | Rolling windows |
|-------|------|-----------------|
| Daily | 1, 7, 14, 28 | 7, 14, 28, 90 |
| Weekly | 1, 4, 13, 52 | 4, 13, 26, 52 |
| Monthly | 1, 3, 6, 12 | 3, 6, 12 |

```python
import math
from pyspark.sql import functions as F
from pyspark.sql.window import Window

def add_features(df, target, id_col, date_col, lags, windows):
    w = Window.partitionBy(id_col).orderBy(date_col)
    for lag in lags:
        df = df.withColumn(f"lag_{lag}", F.lag(target, lag).over(w))
    for n in windows:
        rw = w.rowsBetween(-n, -1)  # excludes the current row (no leakage)
        for name, fn in {"mean": F.mean, "std": F.stddev, "min": F.min, "max": F.max}.items():
            df = df.withColumn(f"rolling_{name}_{n}", fn(target).over(rw))
    d = F.col(date_col)
    df = (df.withColumn("day_of_week", F.dayofweek(d))  # 1=Sun, 7=Sat
            .withColumn("week_of_year", F.weekofyear(d))
            .withColumn("month", F.month(d)).withColumn("quarter", F.quarter(d))
            .withColumn("is_weekend", F.dayofweek(d).isin(1, 7).cast("int")))
    for col, period in {"day_of_week": 7, "month": 12}.items():  # cyclical encoding
        df = (df.withColumn(f"{col}_sin", F.sin(2 * math.pi * F.col(col) / period))
                .withColumn(f"{col}_cos", F.cos(2 * math.pi * F.col(col) / period)))
    return df
```

## Holidays and External Regressors

- `is_holiday`: left-join a `[date, holiday_name]` table on the date column, `fillna(0)`.
- Regressors join by date plus key: promotions (promo_flag, discount_pct) and price by product;
  weather and events by location; economic (CPI, unemployment_rate) by month.
- A regressor must be known at forecast time (lag it otherwise), must improve holdout accuracy,
  and needs a missing-value plan.

## Selection

After the first LightGBM fit, drop features below the 25th percentile of
`booster.feature_importance(importance_type="gain")`. Interaction features (e.g.
`category_x_month`) are string concatenations treated as categoricals.
