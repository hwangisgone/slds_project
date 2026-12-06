# Modeling results (notebooks 06-09)

All numbers come from the CSVs in `data_processed/`. Protocol: fit on 2023, choose on 2024, refit on 2023-2024, score 2025 once.

## Choices made on 2024 validation (`model_choices.csv`)

| Variant (lasso) | Validation AUC | Kept? |
|---|---|---|
| Base lists from 05 | 0.6674 | yes |
| + `dep_bin_summer` | 0.6667 | no (lower) |
| + `rate_origin_hour` | 0.6702 | **yes** (+0.003; added to both models) |
| `class_weight="balanced"` | 0.6682 | no (+0.0008, below the 0.001 rule) |

## Final results on 2025 (`test_results.csv`, cut-off chosen on 2024, miss = 5x false alarm)

| Method | AUC | Precision | Recall | Flagged | Top-10% lift |
|---|---|---|---|---|---|
| Lasso logistic | 0.645 | 0.204 | 0.291 | 14.7% | 2.14 |
| Random forest | 0.645 | 0.211 | 0.281 | 13.7% | 2.23 |
| D. simple logistic (hour, month, origin) | 0.623 | 0.196 | 0.267 | 14.0% | 2.08 |
| B2. route x hour past rate | 0.636 | 0.187 | 0.102 | 5.6% | 1.76 |
| A. earliest flight (flag 3 PM+) | 0.626 | 0.149 | 0.584 | 40.3% | 1.41 |
| B1. route past rate | 0.542 | - | - | 0% | 1.18 |
| C. everyone the same | 0.500 | - | - | 0% | 1.00 |

The 2025 base rate is about 9.9%. Cut-offs are 0.16-0.17 for the models at 5x, 0.26 at 3x and 0.08 at 10x (`threshold.csv`). These sit close to the theoretical 1/(1+r).

## Bootstrap by day, 2025 (`bootstrap_ci.csv`, B = 200, paired days)

- Lasso AUC 0.644 [0.628, 0.660]; forest 0.645 [0.629, 0.661].
- Model minus simple logistic: about +0.021 [+0.015, +0.027] for both. This gap is clearly real.
- Model minus route x hour rate: about +0.009 [-0.005, +0.021]. Not significant on AUC alone.
- Forest minus lasso: +0.0005 [-0.004, +0.006]. No difference, so the interpretable lasso is enough.

## Traveller's choice (`choice_eval.csv`, route-days with 2+ flights, 2025)

Share of picks where the "safest" flight was not disrupted: random pick 89.9%, **lasso 95.6%**, forest 95.3%, route x hour 95.0%, earliest flight 94.6%, simple logistic 94.6%, route rate 89.6% (random, as expected).

## Interpretation

- Strongest predictors: departure hour (early flights are safest, evenings the worst) and month (summer is worst, Sep-Nov best). Airline (F9, B6, OO riskier) and the origin x hour past rate come next (`lasso_coefs.csv`, `rf_importance.csv`).
- Weather climate adds almost nothing. Without it, validation AUC is 0.669 vs 0.670 for the lasso and 0.671 vs 0.670 for the forest.
- Calibration is good above the median score. The lowest-risk deciles under-predict by about 2 points (`calibration.csv`).
- Misses concentrate on bad days (`missed_by_day.csv`). On 7 Dec 2025, 9 Nov 2025 and 30 Nov 2025, about 30-40% of flights were disrupted and almost none were flagged. Booking-time features cannot see these days.
- Sensitivity: AUC holds with a 30-minute cut-off (0.647) and without cancellations (0.650).

## Differences from the proposal to mention in the report

- The data covers 6 airports (ATL, DEN, JFK, MIA, ORD, SFO) and about 403k flights, not 10 airports and 0.8-1.3M flights.
- The flight-number history feature was replaced by the proposal's fallback (route x time-of-day rate), because 27% of 2025 flights have no flight-number history.
- `config.py` uses `SEED = 43`. The handoff says 42.
