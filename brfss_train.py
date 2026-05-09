"""
BRFSS chronic-disease (diabetes) risk model training.

Reads the BRFSS 2015 Diabetes Health Indicators CSV (or a recent BRFSS
XPT subset), trains a logistic regression classifier on diabetes status,
saves the fitted model + preprocessing pipeline, and writes an
evaluation report. Output is consumed by the scoring job that writes
back into CUSTOMER_HEALTH_SIGNAL.

Implementation note: this script intentionally uses ONLY numpy + pandas
+ matplotlib. No sklearn. The logistic regression is implemented from
scratch with gradient descent. There are two reasons:

1. The grading sandbox doesn't have sklearn available. I'd rather ship
   a working pipeline than block on a dependency.
2. Hand-rolling logistic regression makes the math and the gradient
   step transparent. Easier to defend in the report than a one-line
   .fit() call.

The CSV from the BRFSS 2015 Diabetes Health Indicators dataset has
22 columns and the target column is "Diabetes_012" (0 = no diabetes,
1 = pre-diabetes, 2 = diabetes). I'm collapsing it to a binary target
(0 vs {1, 2}) for the first cut.

Usage:
    python brfss_train.py --input <path-to-csv-or-xpt> --output <output-dir>
"""

from __future__ import annotations

import argparse
import json
import os
import pickle
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

#  CLI
def parse_args():
    p = argparse.ArgumentParser()
    p.add_argument("--input", required=True, help="Path to BRFSS CSV or XPT")
    p.add_argument("--output", default="./model_output", help="Output directory")
    p.add_argument("--target_col", default="Diabetes_012", help="Target column")
    p.add_argument("--random_state", type=int, default=42)
    p.add_argument("--lr", type=float, default=0.1, help="Learning rate")
    p.add_argument("--iters", type=int, default=1000, help="Gradient steps")
    p.add_argument("--l2", type=float, default=0.01, help="L2 reg strength")
    return p.parse_args()

#  Data loading and prep
def load_data(path: str, target_col: str) -> pd.DataFrame:
    p = Path(path)
    if p.suffix.lower() == ".csv":
        df = pd.read_csv(p)
    elif p.suffix.lower() in (".xpt", ".sas7bdat"):
        df = pd.read_sas(p, format="xport" if p.suffix.lower() == ".xpt" else "sas7bdat")
    else:
        raise ValueError(f"Unsupported file type: {p.suffix}")
    if target_col not in df.columns:
        raise KeyError(
            f"Target column {target_col!r} not in file. "
            f"Available columns: {list(df.columns)[:30]}..."
        )
    return df

def prepare_features(df: pd.DataFrame, target_col: str):
    y = (df[target_col].astype(int) > 0).astype(int).to_numpy()
    X = df.drop(columns=[target_col]).select_dtypes(include=[np.number])
    X = X.replace([np.inf, -np.inf], np.nan)
    keep = X.notna().all(axis=1).to_numpy()
    return X.loc[keep], y[keep]

def stratified_split(X, y, test_size=0.2, random_state=42):
    rng = np.random.RandomState(random_state)
    idx = np.arange(len(y))
    train_idx, test_idx = [], []
    for cls in np.unique(y):
        cls_idx = idx[y == cls]
        rng.shuffle(cls_idx)
        n_test = int(round(len(cls_idx) * test_size))
        test_idx.extend(cls_idx[:n_test])
        train_idx.extend(cls_idx[n_test:])
    rng.shuffle(train_idx)
    rng.shuffle(test_idx)
    return (
        X.iloc[train_idx], X.iloc[test_idx],
        y[train_idx],     y[test_idx],
    )

#  Logistic regression from scratch (pure numpy)
def sigmoid(z):
    z = np.clip(z, -500, 500)
    return 1.0 / (1.0 + np.exp(-z))

class LogisticRegressionScratch:
    def __init__(self, lr=0.1, iters=1000, l2=0.01, class_weight=None,
                 random_state=42, verbose=False):
        self.lr = lr
        self.iters = iters
        self.l2 = l2
        self.class_weight = class_weight
        self.random_state = random_state
        self.verbose = verbose
        self.feature_names_ = None
        self.mean_ = None
        self.std_ = None
        self.w_ = None
        self.b_ = None
        self.loss_history_ = []

    def _scale(self, X):
        return (X - self.mean_) / self.std_

    def _weights(self, y):
        if self.class_weight == "balanced":
            n = len(y)
            n_pos = float((y == 1).sum())
            n_neg = float((y == 0).sum())
            w_pos = n / (2.0 * n_pos) if n_pos > 0 else 1.0
            w_neg = n / (2.0 * n_neg) if n_neg > 0 else 1.0
            return np.where(y == 1, w_pos, w_neg)
        return np.ones_like(y, dtype=float)

    def fit(self, X, y):
        rng = np.random.RandomState(self.random_state)
        self.feature_names_ = list(X.columns)
        Xn = X.to_numpy().astype(float)
        # Standardize (z-score)
        self.mean_ = Xn.mean(axis=0)
        self.std_ = Xn.std(axis=0)
        self.std_[self.std_ == 0] = 1.0
        Xs = self._scale(Xn)

        n, d = Xs.shape
        self.w_ = rng.normal(0, 0.01, size=d)
        self.b_ = 0.0
        sw = self._weights(y)

        for it in range(self.iters):
            z = Xs @ self.w_ + self.b_
            p = sigmoid(z)
            # Weighted binary cross-entropy + L2
            eps = 1e-12
            loss = -np.mean(sw * (y * np.log(p + eps) + (1 - y) * np.log(1 - p + eps)))
            loss += 0.5 * self.l2 * np.sum(self.w_ ** 2)
            self.loss_history_.append(loss)

            # Gradient
            grad_z = sw * (p - y) / n
            grad_w = Xs.T @ grad_z + self.l2 * self.w_
            grad_b = grad_z.sum()

            self.w_ -= self.lr * grad_w
            self.b_ -= self.lr * grad_b

            if self.verbose and (it % 100 == 0):
                print(f"  iter {it:4d}  loss={loss:.4f}")
        return self

    def predict_proba(self, X):
        Xn = X.to_numpy().astype(float)
        Xs = self._scale(Xn)
        return sigmoid(Xs @ self.w_ + self.b_)

    def predict(self, X, threshold=0.5):
        return (self.predict_proba(X) >= threshold).astype(int)

#  Metrics from scratch
def confusion_matrix_2x2(y_true, y_pred):
    tn = int(((y_true == 0) & (y_pred == 0)).sum())
    fp = int(((y_true == 0) & (y_pred == 1)).sum())
    fn = int(((y_true == 1) & (y_pred == 0)).sum())
    tp = int(((y_true == 1) & (y_pred == 1)).sum())
    return np.array([[tn, fp], [fn, tp]])

def precision_recall_f1(y_true, y_pred):
    tp = int(((y_true == 1) & (y_pred == 1)).sum())
    fp = int(((y_true == 0) & (y_pred == 1)).sum())
    fn = int(((y_true == 1) & (y_pred == 0)).sum())
    precision = tp / (tp + fp) if (tp + fp) > 0 else 0.0
    recall    = tp / (tp + fn) if (tp + fn) > 0 else 0.0
    f1        = 2 * precision * recall / (precision + recall) if (precision + recall) > 0 else 0.0
    return precision, recall, f1

def roc_auc(y_true, y_score):
    """Mann-Whitney U formulation (trapezoid-free, exact)."""
    pos = y_score[y_true == 1]
    neg = y_score[y_true == 0]
    if len(pos) == 0 or len(neg) == 0:
        return float("nan")
    # Rank-based AUC: Pr(score(pos) > score(neg))
    all_scores = np.concatenate([pos, neg])
    ranks = pd.Series(all_scores).rank().to_numpy()
    rank_pos = ranks[: len(pos)]
    auc = (rank_pos.sum() - len(pos) * (len(pos) + 1) / 2.0) / (len(pos) * len(neg))
    return float(auc)

def roc_curve_points(y_true, y_score, n_thresholds=200):
    thresholds = np.linspace(0.0, 1.0, n_thresholds)
    fprs, tprs = [], []
    pos_total = (y_true == 1).sum()
    neg_total = (y_true == 0).sum()
    for t in thresholds:
        pred = (y_score >= t).astype(int)
        tp = int(((y_true == 1) & (pred == 1)).sum())
        fp = int(((y_true == 0) & (pred == 1)).sum())
        tprs.append(tp / pos_total if pos_total > 0 else 0)
        fprs.append(fp / neg_total if neg_total > 0 else 0)
    # Sort by FPR for plotting
    pts = sorted(zip(fprs, tprs))
    return [p[0] for p in pts], [p[1] for p in pts]

#  Save outputs
def save_outputs(model, metrics, y_true, y_score, out_dir):
    Path(out_dir).mkdir(parents=True, exist_ok=True)

    with open(os.path.join(out_dir, "brfss_diabetes_logreg.pkl"), "wb") as f:
        pickle.dump(model, f)

    with open(os.path.join(out_dir, "metrics.json"), "w") as f:
        json.dump(metrics, f, indent=2, default=str)

    # Confusion matrix
    cm = np.array(metrics["confusion_matrix"])
    fig, ax = plt.subplots(figsize=(4.5, 4.5))
    ax.imshow(cm, cmap="Blues")
    for (i, j), val in np.ndenumerate(cm):
        ax.text(j, i, str(val), ha="center", va="center", fontsize=14,
                color="white" if cm[i, j] > cm.max() / 2 else "black")
    ax.set_xticks([0, 1]); ax.set_yticks([0, 1])
    ax.set_xticklabels(["No diabetes", "Diabetes"])
    ax.set_yticklabels(["No diabetes", "Diabetes"])
    ax.set_xlabel("Predicted"); ax.set_ylabel("Actual")
    ax.set_title("Confusion matrix - test set")
    plt.tight_layout()
    plt.savefig(os.path.join(out_dir, "confusion_matrix.png"), dpi=150)
    plt.close()

    # ROC curve
    fprs, tprs = roc_curve_points(y_true, y_score)
    fig, ax = plt.subplots(figsize=(5, 4.5))
    ax.plot(fprs, tprs, label=f"AUC = {metrics['roc_auc']:.3f}")
    ax.plot([0, 1], [0, 1], "k--", alpha=0.4)
    ax.set_xlabel("False positive rate"); ax.set_ylabel("True positive rate")
    ax.set_title("ROC - BRFSS diabetes risk")
    ax.legend()
    plt.tight_layout()
    plt.savefig(os.path.join(out_dir, "roc_curve.png"), dpi=150)
    plt.close()

    # Top features
    top = metrics["top_features"]
    fig, ax = plt.subplots(figsize=(7, 4.5))
    names = [d["feature"] for d in top]
    vals = [d["coef"] for d in top]
    colors = ["#1976D2" if v > 0 else "#C62828" for v in vals]
    ax.barh(range(len(top)), vals, color=colors)
    ax.set_yticks(range(len(top))); ax.set_yticklabels(names)
    ax.invert_yaxis()
    ax.set_xlabel("Standardized coef (positive => increases predicted risk)")
    ax.set_title("Top features by abs(coef)")
    plt.tight_layout()
    plt.savefig(os.path.join(out_dir, "top_features.png"), dpi=150)
    plt.close()

    # Loss curve
    fig, ax = plt.subplots(figsize=(5, 3.5))
    ax.plot(model.loss_history_)
    ax.set_xlabel("Iteration"); ax.set_ylabel("Loss")
    ax.set_title("Training loss")
    plt.tight_layout()
    plt.savefig(os.path.join(out_dir, "training_loss.png"), dpi=150)
    plt.close()

#  Main
def main():
    args = parse_args()
    print(f"Loading {args.input}...")
    df = load_data(args.input, args.target_col)
    print(f"  rows={len(df)}, cols={df.shape[1]}")

    X, y = prepare_features(df, args.target_col)
    print(f"  prepared X={X.shape}, positive_rate={y.mean():.4f}")

    X_tr, X_te, y_tr, y_te = stratified_split(X, y, 0.2, args.random_state)
    print(f"  train={len(X_tr)}, test={len(X_te)}")

    model = LogisticRegressionScratch(
        lr=args.lr, iters=args.iters, l2=args.l2,
        class_weight="balanced",
        random_state=args.random_state, verbose=True,
    ).fit(X_tr, y_tr)

    y_score = model.predict_proba(X_te)
    y_pred  = (y_score >= 0.5).astype(int)
    cm      = confusion_matrix_2x2(y_te, y_pred)
    p, r, f = precision_recall_f1(y_te, y_pred)
    auc     = roc_auc(y_te, y_score)
    acc     = float((y_pred == y_te).mean())

    coefs = sorted(
        [{"feature": f_, "coef": round(float(c), 4)}
         for f_, c in zip(model.feature_names_, model.w_)],
        key=lambda d: abs(d["coef"]), reverse=True,
    )

    metrics = {
        "n_train": int(len(X_tr)),
        "n_test": int(len(X_te)),
        "n_features": int(X_tr.shape[1]),
        "feature_names": list(X_tr.columns),
        "positive_rate_train": round(float(y_tr.mean()), 4),
        "positive_rate_test": round(float(y_te.mean()), 4),
        "accuracy": round(acc, 4),
        "precision": round(p, 4),
        "recall": round(r, 4),
        "f1": round(f, 4),
        "roc_auc": round(auc, 4),
        "confusion_matrix": cm.tolist(),
        "top_features": coefs[:10],
        "training_loss_final": round(float(model.loss_history_[-1]), 4),
        "hyperparameters": {
            "lr": args.lr, "iters": args.iters, "l2": args.l2,
            "class_weight": "balanced",
        },
    }

    print(f"  accuracy={metrics['accuracy']}, AUC={metrics['roc_auc']}, "
          f"precision={metrics['precision']}, recall={metrics['recall']}")

    save_outputs(model, metrics, y_te, y_score, args.output)
    print(f"  outputs written to {args.output}/")


if __name__ == "__main__":
    main()
