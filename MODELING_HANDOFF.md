# Modeling handoff: flight disruption project (SLDS)

Read this before touching the modeling notebooks. It records what the data looks like, which features
to use, how each one is encoded, and why. All decisions come from the EDA (`notebooks/03_eda.ipynb`).
Do not change a decision without a validation result that justifies it, and write the reason in a code comment.

Code style the project owner wants: readable, non-condensed, one step per line, short `#` comment above
each step, and a comment for any change or unusual decision. Python + **polars** (not pandas) + scikit-learn.

---

## 1. Goal and target

- **Question:** at booking time, which flights are likely to be badly disrupted?
- **Unit:** one scheduled flight (one row).
- **Target:** `disrupt = 1` if the flight was cancelled OR departed 60+ minutes late (`Cancelled == 1 | DepDelay >= 60`).
- **Scope:** non-stop flights where both origin and destination are in ATL, DEN, JFK, MIA, ORD, SFO; 2023-2025.
- **Audience:** a traveller choosing an airline / departure time. Only information known at booking may be used.

## 2. Data files (all in `CLEANED_PATH`, set in `analysis/config.py`)

| File | Made by | What it is |
|---|---|---|
| `flights_clean.parquet` | load+clean notebook | Full cleaned data, never modified downstream. 402,652 flights. |
| `typical_weather.csv` | `04_weather` | Typical weather by airport x month x local hour (2023-2024 only). Optional. |
| `model_data.parquet` | `05_features` | **The modeling table.** Features + target + split + a few ID columns. Read this, not `flights_clean`. |
| `feature_list.txt` | `05_features` | Which columns each model uses (format below). |
| `flightno_coverage.csv` | `05_features` | Share of flights with no flight-number history, per split. |
| `baseline_tbl.csv` | `06_baselines` | Baseline AUCs. |
| `predictions.parquet`, `models.pkl` | `07_models` | 2024 + 2025 predictions and the final fitted models. Read by 08-09. |

`config.py` exports `CLEANED_PATH`, `FIG_PATH`, `SEED` (=42). (The original starter used `PROC` / `FIG`; those names no longer exist.)

### `feature_list.txt` format

```
NUM: <comma-separated numeric columns for the logistic model>
CAT: <comma-separated categorical columns for the logistic model>
NUM_TREE: <numeric columns for the random forest>
CAT_TREE: <categorical columns for the random forest>
```

`helpers.read_features()` returns `(NUM, CAT)` only. Read the `_TREE` lines like this:

```python
lines = dict(line.split(": ") for line in (CLEANED_PATH / "feature_list.txt").read_text().splitlines())
NUM_TREE = lines["NUM_TREE"].split(",")
CAT_TREE = lines["CAT_TREE"].split(",")
```

### Columns in `model_data.parquet`

- **Target and split:** `disrupt`, `split`
- **ID columns (NOT features, kept for 06-09):** `FlightDate` (bootstrap by day), `Origin`, `Reporting_Airline`, `Month`, `route`, `dep_hour` (break-downs in 08-09), `rate_route_hour` (baseline score)
- **Feature columns:** everything in the four lists above

Raw outcome columns are **not** in this file. Sensitivity checks that need them (e.g. a 30-minute cut-off,
excluding cancellations) read `DepDelay` / `Cancelled` from `flights_clean.parquet`.

## 3. Splits (time-based, never random)

| `split` value | Year | Flights | Use |
|---|---|---|---|
| `train` | 2023 | 136,143 | Fit while tuning |
| `validation` | 2024 | 133,325 | Tune, compare models, pick the cut-off |
| `test` | 2025 | 133,184 | Score **once**, at the very end, after a refit on train + validation |

Note: the split is called `"validation"`, not `"valid"` (the original starter code used `"valid"`).
Never tune, choose features or choose a threshold using 2025.

## 4. Never use as features (leakage)

`DepDelay`, `Cancelled`, `CancellationCode`, `Diverted`, `disrupt`, and any post-departure BTS column
(DepTime, TaxiOut, Wheels*, ArrDelay, delay-cause columns, Div*). `05_features` stops with an assert if
any of these (or a dropped column) enters a feature list, and a second assert checks `model_data.parquet`.

## 5. Features and encoding

`make_model(num, cat, model)` in `helpers.py` standard-scales the numeric columns and one-hot encodes the
categorical ones (`handle_unknown="ignore"`). So "one-hot" below means "put it in the CAT list"; no dummy
columns are stored.

| Feature | Meaning | Logistic (lasso) | Random forest |
|---|---|---|---|
| `dep_bin` | Departure hour bin: `early_5_8`, `midday_9_14`, `afternoon_15_18`, `evening_19_20`, `late_night_21_4` | CAT | not used |
| `dep_hour` | Scheduled departure hour (0-23) | not used | NUM |
| `Month` | 1-12 | CAT | CAT |
| `DayOfWeek` | 1 = Mon ... 7 = Sun (weak) | CAT | CAT |
| `Origin`, `Dest` | Airport codes | CAT | CAT |
| `airline_grp` | Airline, with 9E, YX, MQ, OH merged into `Other` | CAT | CAT |
| `rate_route` | Past disruption rate of the route (shrunk) | NUM | NUM |
| `rate_airline_origin` | Past rate of airline x origin airport (shrunk) | NUM | NUM |
| `rate_origin_hour` | Past rate of origin x dep_hour (optional, switch) | NUM | NUM |
| `near_hol` | 1 if within 2 days of a US federal holiday | NUM | NUM |
| `o_precip, o_wind, o_temp, o_vis, o_snowy` | Typical weather at origin, month x departure hour | NUM | NUM |
| `d_precip, d_wind, d_temp, d_vis, d_snowy` | Typical weather at destination, month x arrival hour | NUM | NUM |
| `dep_bin_summer` | Hour bin x summer interaction (optional, switch) | CAT | not used (trees find it) |

Hours 2-4 were not named in the EDA decision ("late night 21-1"); they have very few flights and were put in the late-night bin.

Disruption rate by hour bin (2023-2024): early 5.0%, midday 8.6%, late night 12.5%, afternoon 13.3%, evening 17.2%.

### On/off switches (top of `05_features`)

| Switch | Current value | Meaning |
|---|---|---|
| `ADD_HOUR_SUMMER` | `False` | Adds `dep_bin_summer` to the logistic CAT list. Decision: keep only if it improves **validation** AUC. |
| `ADD_ORIGIN_HOUR_RATE` | `False` | Adds `rate_origin_hour`. Not tested in EDA (suggested afterwards). |

To test a switch: set it to `True`, re-run `05_features`, then re-run `07_models` and compare validation AUC.

## 6. Dropped features and why

| Dropped | Why |
|---|---|
| `Distance`, `CRSElapsedTime` | Weak in EDA (under 2 percentage points spread across bins) and fixed by route, which `rate_route` already covers. Also redundant with each other. |
| `Year` | The test year 2025 never appears in training, so a year effect cannot be learned for it. |
| `route` as one-hot | About 30 sparse columns; covered by Origin + Dest + `rate_route`. |
| `arr_hour` | Almost fixed by `dep_hour` + route. Only used to join destination weather. |
| `overnight` flag (starter) | Nearly the same flights as the late-night bin. |
| Flight-number past rate | Not used as a feature: 27% of 2025 flights have no flight-number history (vs 1-2% in 2023-2024), so it would be missing/shrunk for a quarter of the test set. Only reported in `flightno_coverage.csv`. |

## 7. Past-rate (history) features and leakage control

Built with `helpers.add_past_rate(df, keys, name, m=50)`:

- For 2023-2024 rows: rate of flights with the same keys on **earlier days only** (same-day flights excluded).
- For 2025 rows: history frozen at the end of 2024 (no 2025 outcome is ever used).
- Shrinkage: `(k_before + overall * m) / (n_before + m)` with `m = 50`, where `overall` = 2023 disruption rate. A group with few past flights stays near the average.
- Each call also adds `<name>_n` (number of past flights); these are not features.

| Name | Keys | Role |
|---|---|---|
| `rate_route` | `["route"]` | Feature |
| `rate_airline_origin` | `["Reporting_Airline", "Origin"]` | Feature (EDA: some airlines are bad only at their hub) |
| `rate_origin_hour` | `["Origin", "dep_hour"]` | Optional feature (switch) |
| `rate_route_hour` | `["route", "dep_hour"]` | **Baseline score only** (proposal fallback), not a feature |
| `rate_flightno` | `["Reporting_Airline", "Flight_Number_Reporting_Airline"]` | Coverage report only |

Observed on 2023-2024: mean `rate_route` is 0.102 for fine flights vs 0.106 for disrupted ones; `rate_airline_origin` 0.100 vs 0.111.
The rates separate the classes only weakly on their own; check their importance in 07 before leaning on them in the write-up.

Typical weather is computed from 2023-2024 only, by airport x month x hour, so it is "climate", not day-of weather (which would be leakage at booking time).

## 8. Models (`07_models`)

- **Lasso logistic regression:** `LogisticRegressionCV(Cs=10, l1_ratios=[1.0], solver="saga", scoring="roc_auc", cv=3, max_iter=1000, random_state=SEED, use_legacy_attributes=False)` on `NUM` / `CAT`. Coefficients saved to `lasso_coefs.csv` (0 = dropped).
- **Random forest:** `RandomForestClassifier(n_estimators=300, min_samples_leaf=50, random_state=SEED)` on `NUM_TREE` / `CAT_TREE`. Permutation importance (AUC drop) on up to 20,000 validation rows, saved to `rf_importance.csv`.
- Fit on `train`, compare on `validation` against the `rate_route_hour` baseline; then refit on train + validation and score `test` once.
- Rows with a missing feature are dropped (currently there are none).
- To try (from EDA): `class_weight="balanced"` in the logistic model, compared on validation AUC and precision/recall.
- If slow: `max_samples=0.3` in the forest, `Cs=5` in the lasso, or sample training rows. Never sample test rows.

## 9. Baselines (`06_baselines`)

A. "Book the earliest flight": score = `dep_hour`; rule "flag 3 pm or later".
B. Route x hour past rate (`rate_route_hour`).
C. Everyone the same: AUC = 0.5 (floor, mention only).
D. Plain logistic regression on `dep_hour`, `Month`, `Origin` (the "simple model").
The models only matter if they beat these on 2025.

## 10. Metrics and threshold (`08_threshold`)

- 9.9% of flights are disrupted, so **accuracy is misleading** (always "on time" scores ~90%).
- Compare models by **ROC-AUC** and **precision / recall** at a chosen cut-off.
- Pick the cut-off from the **cost curve** (`helpers.cost_curve(y, p, c_fa, c_miss)`), **on 2024 validation only**, not 0.5. Check whether the choice changes when a miss costs 3x, 5x, 10x a false alarm.
- Apply the chosen cut-off to 2025 once, models and baselines side by side. Report lift of the top 10% flagged.

## 11. Uncertainty and diagnosis (`09_diagnosis`)

- Disruptions cluster on bad days: the **worst 5% of days hold 15.5% of all disruptions** (about 3x their share). Flights on the same day are not independent.
- So confidence intervals use a **bootstrap by whole days** (`helpers.boot_metrics`, B = 200, seed 42), including the model-minus-baseline AUC difference on the same resampled days.
- Also: calibration (does a 20% score mean 20%?), errors by airport / airline / month, missed disruptions by day, top false alarms.
- Sensitivity checks: 30- vs 60-minute threshold; excluding cancellations; leaving out weather features.

## 12. EDA findings behind the decisions

- **Hour:** risk climbs through the day and peaks in the evening (around 7 PM); the curve is bent, hence bins for the logistic model.
- **Season:** summer months are worst; summer evenings are over 25% disrupted vs about 10% in fall, which motivates the hour x summer interaction.
- **Airline:** clear spread between airlines (F9 and B6 among the worst); 9E, YX, MQ (and OH, 8 flights) have too few flights for their own column.
- **Airport:** origins differ by more than their CIs (MIA stands out); Origin and Dest kept as one-hot.
- **Airline x airport:** some airlines are bad only at certain airports, so this goes through `rate_airline_origin`, not a one-hot interaction.
- **Routes:** small routes scatter far from the average (funnel shape = noise), hence shrinkage (m = 50) instead of raw route rates or route one-hot.
- **Distance / scheduled time:** nearly flat and redundant with each other; dropped.
- **Day of week:** weak; kept as one-hot only because it is cheap (the lasso can drop it).
- **Bad days:** one-off system-wide events stay in the data (not removed): CrowdStrike outage (July 2024), FAA NOTAM outage (January 2023), winter storms.

## 13. Notebook order and helpers

```
config.py, helpers.py        settings and shared functions
01-02  load + clean          -> flights_clean.parquet
03_eda                       plots and the decision table
04_weather (optional)        -> typical_weather.csv
05_features                  -> model_data.parquet, feature_list.txt, flightno_coverage.csv
06_baselines                 -> baseline_tbl.csv
07_models                    -> predictions.parquet, models.pkl, lasso_coefs.csv, rf_importance.csv
08_threshold                 -> threshold.csv and cost tables (cut-off chosen on 2024)
09_diagnosis                 -> bootstrap_ci.csv, audits, failure cases
```

Helpers in `helpers.py`: `save_fig` (saves to `FIG_PATH`), `rate_by`, `auc`, `pr` (precision / recall / share flagged),
`add_past_rate`, `cost_curve`, `boot_metrics`, `read_features`, `make_model`, `permutation_importance_auc`.

## 14. Open items and limitations

Open:
- Test `ADD_HOUR_SUMMER` and `ADD_ORIGIN_HOUR_RATE` on validation AUC; keep only what helps, and say so in the report.
- Try `class_weight="balanced"` in the logistic model.
- 06 and 07 were rebuilt from the starter (reading `model_data.parquet`, split `"validation"`, separate tree lists) and tested on synthetic data only; run them on the real data.
- Check the importance of the past-rate features (they separate the classes only weakly on 2023-2024).

Limitations to state in the report:
- One-off system-wide events (CrowdStrike July 2024, FAA NOTAM January 2023, winter storms) cannot be predicted from booking-time features.
- Label noise near the 60-minute cut-off (a 58- vs 62-minute delay flips the label).
- Flight numbers change between years: 27% of 2025 flights have no flight-number history.
- Typical weather is climate, not the actual weather on the day.
- Only two training years, so each month's effect rests on two seasons.
