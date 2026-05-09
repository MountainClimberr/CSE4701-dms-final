"""
Auto-retrain trigger.

Re-trains the model when the unstructured-data source has grown past a
threshold since the last training run. Threshold is checked on every
quote request (single COUNT against an indexed column). Retraining
itself runs in a background thread so user requests stay snappy.
"""
import os, json, logging, subprocess, sys, threading
from datetime import datetime
from sqlalchemy import func
from .db import SessionLocal, DB_CONN
from .models import CustomerHealthSignal, ExternalDataset
from . import scoring

logger = logging.getLogger(__name__)

# --- tuneable ---
RETRAIN_ROW_DELTA = int(os.environ.get("RETRAIN_ROW_DELTA", "1000"))
STATE_FILE = os.path.join(
    os.path.dirname(__file__), "..", "ml_output", "retrain_state.json"
)
TRAIN_SCRIPT = os.path.join(
    os.path.dirname(__file__), "..", "brfss_train.py"
)
MODEL_PATH = os.path.join(
    os.path.dirname(__file__), "..", "ml_output", "brfss_diabetes_logreg.pkl"
)

_retrain_lock = threading.Lock()
_retrain_running = False


def _read_state():
    if not os.path.exists(STATE_FILE):
        return {"last_train_row_count": 0,
                "last_train_at": None,
                "model_version": "brfss_2015_v1"}
    with open(STATE_FILE) as f:
        return json.load(f)


def _write_state(d):
    os.makedirs(os.path.dirname(STATE_FILE), exist_ok=True)
    with open(STATE_FILE, "w") as f:
        json.dump(d, f, indent=2)


def current_unstructured_row_count(session):
    """How many BRFSS_RESPONSE rows are in CUSTOMER_HEALTH_SIGNAL?
    These are the unstructured-data rows that drive retraining."""
    return (session.query(func.count(CustomerHealthSignal.signal_id))
                   .filter(CustomerHealthSignal.signal_type == "BRFSS_RESPONSE")
                   .scalar() or 0)


def needs_retrain(session):
    state = _read_state()
    rows_now = current_unstructured_row_count(session)
    delta = rows_now - state["last_train_row_count"]
    return delta >= RETRAIN_ROW_DELTA, rows_now, delta


def _retrain_worker(rows_now):
    global _retrain_running
    try:
        logger.info("retrain start: %d unstructured rows", rows_now)
        data_path = os.environ.get(
            "RETRAIN_DATA_PATH",
            os.path.join(os.path.dirname(__file__), "..",
                         "diabetes_012_health_indicators_BRFSS2015.csv")
        )
        new_version = "auto_" + datetime.utcnow().strftime("%Y%m%d_%H%M%S")
        result = subprocess.run(
            [sys.executable, TRAIN_SCRIPT,
             "--data-path",   data_path,
             "--output-dir",  os.path.dirname(MODEL_PATH),
             "--version-tag", new_version],
            capture_output=True, text=True, timeout=600
        )
        if result.returncode != 0:
            logger.error("retrain failed: %s", result.stderr[-500:])
            return
        scoring.reload(MODEL_PATH)
        _write_state({
            "last_train_row_count": rows_now,
            "last_train_at": datetime.utcnow().isoformat(),
            "model_version": new_version
        })
        logger.info("retrain complete; model swapped")
    except Exception:
        logger.exception("retrain worker crashed")
    finally:
        _retrain_running = False


def maybe_trigger_retrain():
    global _retrain_running
    if _retrain_running:
        return False
    with _retrain_lock:
        if _retrain_running:
            return False
        with SessionLocal() as session:
            should, rows_now, delta = needs_retrain(session)
        if not should:
            return False
        _retrain_running = True
    t = threading.Thread(target=_retrain_worker,
                         args=(rows_now,), daemon=True)
    t.start()
    return True


def force_retrain():
    global _retrain_running
    if _retrain_running:
        return False, "already running"
    with _retrain_lock:
        if _retrain_running:
            return False, "already running"
        with SessionLocal() as session:
            rows_now = current_unstructured_row_count(session)
        _retrain_running = True
    t = threading.Thread(target=_retrain_worker,
                         args=(rows_now,), daemon=True)
    t.start()
    return True, "started; rows_now=" + str(rows_now)


def status():
    state = _read_state()
    with SessionLocal() as session:
        rows_now = current_unstructured_row_count(session)
    state["current_row_count"] = rows_now
    state["delta_since_train"] = rows_now - state["last_train_row_count"]
    state["threshold"] = RETRAIN_ROW_DELTA
    state["running"] = _retrain_running
    return state
