import matplotlib.pyplot as plt
import numpy as np
import polars as pl
from sklearn.metrics import roc_auc_score

from config import FIG_PATH, CLEANED_PATH, SEED

def save_fig(fig, name):
    fig.tight_layout()
    fig.savefig(FIG_PATH / name, dpi=200)
    plt.show()

def rate_by(df, *cols):
    """Disruption rate and number of flights per group."""
    cols = list(cols)
    out = df.group_by(cols).agg(
        rate=pl.col("disrupt").mean(),
        n=pl.len(),
    )
    return out.sort(cols)


def auc(y, s):
    """AUC: chance a random disrupted flight gets a higher score than a random fine one.
    0.5 = coin flip, 1 = perfect."""
    return roc_auc_score(np.asarray(y), np.asarray(s))


def pr(y, flag):
    """precision = flagged and actually disrupted / all flagged flights
    recall    = flagged and actually disrupted / all actually disrupted flights"""
    y = np.asarray(y) == 1
    flag = np.asarray(flag)
    hits = (flag & y).sum()
    return {
        "precision": hits / max(flag.sum(), 1),
        "recall": hits / max(y.sum(), 1),
        "flagged": flag.mean(),
    }


def add_past_rate(df, keys, name, m=50):
    """Past disruption rate of similar flights, using only EARLIER days (Part 5).
    2025 rows use all of 2023-2024 (history frozen at the end of 2024).
    Rates resting on few flights are pulled toward the overall average (m = strength)."""
    hist = df.filter(pl.col("Year") <= 2024)
    overall = df.filter(pl.col("Year") == 2023)["disrupt"].mean()

    # 2023-2024: counts from all days before this one
    daily = hist.group_by(keys + ["FlightDate"]).agg(
        n=pl.len().cast(pl.Int64),
        k=pl.col("disrupt").sum().cast(pl.Int64),
    )
    daily = daily.sort(keys + ["FlightDate"])
    running = daily.with_columns(
        n_before=(pl.col("n").cum_sum() - pl.col("n")).over(keys),
        k_before=(pl.col("k").cum_sum() - pl.col("k")).over(keys),
    ).drop("n", "k")

    # 2025: counts from all of 2023-2024
    frozen = hist.group_by(keys).agg(
        n_before=pl.len().cast(pl.Int64),
        k_before=pl.col("disrupt").sum().cast(pl.Int64),
    )

    early = hist.join(running, on=keys + ["FlightDate"], how="left")
    late = df.filter(pl.col("Year") == 2025).join(frozen, on=keys, how="left")
    out = pl.concat([early, late])

    out = out.with_columns(pl.col("n_before", "k_before").fill_null(0))
    out = out.with_columns(
        ((pl.col("k_before") + overall * m) / (pl.col("n_before") + m)).alias(name),
        pl.col("n_before").alias(f"{name}_n"),
    )
    return out.drop("n_before", "k_before")


def cost_curve(y, p, c_fa, c_miss):
    """Total cost of mistakes at each threshold."""
    y = np.asarray(y)
    p = np.asarray(p)
    thr = np.round(np.arange(0.01, 0.61, 0.01), 2)

    fa = np.array([((p >= t) & (y == 0)).sum() for t in thr])
    miss = np.array([((p < t) & (y == 1)).sum() for t in thr])
    total = c_fa * fa + c_miss * miss

    return pl.DataFrame({
        "thr": thr,
        "false_alarms": fa,
        "misses": miss,
        "total_cost": total,
        "cost_per_flight": total / len(y),
    })


def boot_metrics(df, score, thr, B=200):
    """Bootstrap by day: redraw whole days with replacement, recompute metrics B times (Part 9)."""
    rng = np.random.default_rng(SEED)
    days = df.partition_by("FlightDate")
    rows = []
    for _ in range(B):
        picks = rng.integers(0, len(days), len(days))
        d = pl.concat([days[i] for i in picks])
        y = d["disrupt"].to_numpy()
        s = d[score].to_numpy()
        rows.append({"auc": auc(y, s), **pr(y, s >= thr)})
    return pl.DataFrame(rows)


def read_features():
    """The feature lists saved by the features notebook (Parts 6-7)."""
    text = (CLEANED_PATH / "feature_list.txt").read_text()
    lines = dict(line.split(": ") for line in text.splitlines())
    return lines["NUM"].split(","), lines["CAT"].split(",")


def permutation_importance_auc(model, X, y, cols, n_repeats=3):
    """How much AUC drops when one column is shuffled (bigger drop = more important).
    Same idea as sklearn's permutation_importance, written for polars data (Part 7)."""
    rng = np.random.default_rng(SEED)
    base = auc(y, model.predict_proba(X)[:, 1])
    rows = []
    for col in cols:
        drops = []
        for _ in range(n_repeats):
            shuffled = pl.Series(col, rng.permutation(X[col].to_numpy()))
            X_shuf = X.with_columns(shuffled)
            drops.append(base - auc(y, model.predict_proba(X_shuf)[:, 1]))
        rows.append({"feature": col, "importance": float(np.mean(drops))})
    return pl.DataFrame(rows).sort("importance", descending=True)

def make_model(num, cat, model):
    """Pipeline: standard-scale the numeric columns, one-hot encode the categorical ones, then the model.
    handle_unknown="ignore": a category never seen in training (e.g. a new month level) becomes all zeros
    instead of an error. Works directly on polars data frames (sklearn reads the column names)."""
    from sklearn.compose import ColumnTransformer
    from sklearn.pipeline import Pipeline
    from sklearn.preprocessing import OneHotEncoder, StandardScaler

    prep = ColumnTransformer([
        ("num", StandardScaler(), num),
        ("cat", OneHotEncoder(handle_unknown="ignore"), cat),
    ])
    return Pipeline([("prep", prep), ("model", model)])
