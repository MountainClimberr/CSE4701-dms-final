"""
Data-driven scoring module. Loads the BRFSS logistic-regression pickle
trained in Part 3 and scores a feature vector.
"""
import os, pickle, sys, threading
import numpy as np

# Make the custom class resolvable during unpickling
try:
    import brfss_train as _bt
    _main = sys.modules.get("__main__")
    if _main is not None and not hasattr(_main, "LogisticRegressionScratch"):
        _main.LogisticRegressionScratch = _bt.LogisticRegressionScratch
except Exception:
    pass

FEATURE_ORDER = [
    "HighBP","HighChol","CholCheck","BMI","Smoker","Stroke",
    "HeartDiseaseorAttack","PhysActivity","Fruits","Veggies",
    "HvyAlcoholConsump","AnyHealthcare","NoDocbcCost","GenHlth",
    "MentHlth","PhysHlth","DiffWalk","Sex","Age","Education","Income"
]

DEFAULT_PATH = os.path.join(
    os.path.dirname(__file__), "..", "ml_output", "brfss_diabetes_logreg.pkl"
)

_MODEL = None
_MODEL_LOCK = threading.Lock()


def get_model(path=None):
    global _MODEL
    if _MODEL is None:
        with _MODEL_LOCK:
            if _MODEL is None:
                _MODEL = _load(path or DEFAULT_PATH)
    return _MODEL


def reload(path=None):
    global _MODEL
    with _MODEL_LOCK:
        _MODEL = _load(path or DEFAULT_PATH)


def _load(path):
    with open(path, "rb") as f:
        obj = pickle.load(f)
    if isinstance(obj, dict):
        params = obj
    else:
        params = {
            "weights": np.asarray(getattr(obj, "w_")),
            "bias":    float(getattr(obj, "b_")),
            "mean":    np.asarray(getattr(obj, "mean_")),
            "std":     np.asarray(getattr(obj, "std_")),
        }
    for k in ("weights", "bias", "mean", "std"):
        if k not in params:
            raise ValueError("model pickle missing key: " + k)
    return params


def _sigmoid(z):
    return 1.0 / (1.0 + np.exp(-z))


def score(feature_dict):
    params = get_model()
    missing = [f for f in FEATURE_ORDER if f not in feature_dict]
    if missing:
        raise ValueError("missing features: " + ", ".join(missing))

    x = np.array([feature_dict[f] for f in FEATURE_ORDER], dtype=float)
    x_std = (x - params["mean"]) / (params["std"] + 1e-8)
    logit = float(np.dot(x_std, params["weights"]) + params["bias"])
    prob = float(_sigmoid(logit))
    conf = abs(prob - 0.5) * 2

    if prob >= 0.70:
        band = "HIGH"
    elif prob >= 0.40:
        band = "MEDIUM"
    else:
        band = "LOW"

    return prob, conf, band
