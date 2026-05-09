"""
Entry point. Run with:
    python run.py
"""
import os, sys

_ROOT = os.path.dirname(os.path.abspath(__file__))
if _ROOT not in sys.path:
    sys.path.insert(0, _ROOT)
import brfss_train  # noqa: E402
sys.modules["__main__"].LogisticRegressionScratch = brfss_train.LogisticRegressionScratch

from app import create_app  # noqa: E402
from app.db import engine, DB_CONN  # noqa: E402
from app.models import Base  # noqa: E402


def init_db_if_needed():
    """Create tables on first run if using SQLite. For Azure SQL the 