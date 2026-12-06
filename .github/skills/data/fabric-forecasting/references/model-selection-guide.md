# Model Selection and Hyperparameter Guide

Reference for the `fabric-forecasting` skill (NB05 Train/Optuna).

| Model | Use for | Watch out |
|-------|---------|-----------|
| LightGBM | 100+ series, external features | Needs features; cannot extrapolate beyond training range |
| Prophet | 1-10 series, strong seasonality and holidays | Fits each series separately (slow, memory heavy) |
| Croston / SBA / TSB | Intermittent or lumpy demand (high ADI) | Point forecast only |

## LightGBM

```python
lgb_params = {"objective": "regression", "metric": "rmse", "boosting_type": "gbdt",
              "num_leaves": 31, "learning_rate": 0.05, "feature_fraction": 0.8,
              "bagging_fraction": 0.8, "bagging_freq": 5, "verbose": -1,
              "n_estimators": 500, "early_stopping_rounds": 50}

def objective(trial):  # Optuna search space; return holdout RMSE
    params = lgb_params | {
        "num_leaves": trial.suggest_int("num_leaves", 15, 127),
        "learning_rate": trial.suggest_float("learning_rate", 0.01, 0.3, log=True),
        "feature_fraction": trial.suggest_float("feature_fraction", 0.5, 1.0),
        "bagging_fraction": trial.suggest_float("bagging_fraction", 0.5, 1.0),
        "min_child_samples": trial.suggest_int("min_child_samples", 5, 100),
        "reg_alpha": trial.suggest_float("reg_alpha", 1e-8, 10.0, log=True),
        "reg_lambda": trial.suggest_float("reg_lambda", 1e-8, 10.0, log=True),
    }
    return train_and_score(params)
```

## Prophet

```python
from prophet import Prophet

m = Prophet(yearly_seasonality=True, weekly_seasonality=True,
            daily_seasonality=False,  # only for sub-daily data
            seasonality_mode="multiplicative", changepoint_prior_scale=0.05,
            seasonality_prior_scale=10.0, holidays_prior_scale=10.0, interval_width=0.95)
m.add_country_holidays(country_name="US")
m.add_regressor("promo_flag")
```

## Croston (alpha 0.15)

Smooth non-zero demand size `z` and the interval `p` between non-zero periods with the same alpha;
forecast = `z / p` (SBA multiplies by `1 - alpha / 2`).

## Metrics

| Metric | Formula | Avoid when |
|--------|---------|------------|
| RMSE | sqrt(mean(e^2)) | Series on different scales |
| MAE | mean(abs(e)) | Large errors must be penalized |
| MAPE | mean(abs(e / actual)) * 100 | Actuals contain zeros |
| SMAPE | mean(2 * abs(e) / (abs(actual) + abs(forecast))) * 100 | Near-zero values |
| WAPE | sum(abs(e)) / sum(actual) * 100 | Single series |
| Coverage | % of actuals inside the prediction interval | Point forecasts |

## Splits and Reconciliation

- Default (3+ years): test = last horizon, validation = the horizon before it, train = the rest.
  Use expanding or sliding windows when patterns drift; never score on training data.
- Hierarchies (product -> category -> total): start bottom-up; move to MinT/WLS optimal
  reconciliation only if accuracy suffers.
