"""
Flask routes. Thin wrapper around workflow.py and retrain.py.
"""
import logging
from datetime import datetime
from flask import (Blueprint, render_template, request,
                   redirect, url_for, flash)
from .db import SessionLocal, DB_CONN
from .models import Product, Quote, Customer, CustomerHealthSignal, ExternalDataset
from .workflow import run_quote_workflow
from .scoring import FEATURE_ORDER
from . import retrain

logger = logging.getLogger(__name__)
bp = Blueprint("main", __name__)


@bp.before_app_request
def maybe_retrain():
    try:
        retrain.maybe_trigger_retrain()
    except Exception:
        logger.exception("retrain check failed (non-fatal)")


@bp.route("/")
def home():
    with SessionLocal() as session:
        products = session.query(Product).all()
        recent   = (session.query(Quote)
                    .order_by(Quote.quote_date.desc())
                    .limit(10).all())
    return render_template("home.html", products=products, recent=recent,
                           db_conn=_redact(DB_CONN))


@bp.route("/quote", methods=["GET", "POST"])
def quote():
    if request.method == "GET":
        with SessionLocal() as session:
            products = session.query(Product).all()
        return render_template("quote_form.html",
                               products=products,
                               feature_order=FEATURE_ORDER)

    try:
        form = _parse_form(request.form)
    except (KeyError, ValueError) as e:
        flash(f"Invalid input: {e}", "error")
        return redirect(url_for("main.quote"))

    state = retrain.status()
    with SessionLocal() as session:
        ds = (session.query(ExternalDataset)
                     .filter(ExternalDataset.dataset_code == "BRFSS_2015")
                     .first())
        if ds is None:
            flash("EXTERNAL_DATASET row 'BRFSS_2015' missing. Run sql/seed.sql.",
                  "error")
            return redirect(url_for("main.quote"))
        result = run_quote_workflow(session, form, ds.dataset_id,
                                    state["model_version"])
    return render_template("quote_result.html", result=result)


@bp.route("/admin")
def admin():
    state = retrain.status()
    with SessionLocal() as session:
        n_customers = session.query(Customer).count()
        n_quotes    = session.query(Quote).count()
        n_signals   = session.query(CustomerHealthSignal).count()
    return render_template("admin.html", state=state,
                           n_customers=n_customers, n_quotes=n_quotes,
                           n_signals=n_signals)


@bp.route("/admin/retrain", methods=["POST"])
def admin_retrain():
    started, msg = retrain.force_retrain()
    flash(f"Manual retrain: {msg}", "ok" if started else "error")
    return redirect(url_for("main.admin"))


# ---------- helpers ------------------------------------------------------
def _redact(s):
    import re
    return re.sub(r"://([^:]+):[^@]+@", r"://\1:***@", s)


def _parse_form(f):
    out = {
        "first_name":  f["first_name"].strip(),
        "last_name":   f["last_name"].strip(),
        "dob":         datetime.strptime(f["dob"], "%Y-%m-%d").date(),
        "gender":      f["sex"].strip()[:1].upper(),
        "postal_code": f["postal_code"].strip(),
        "product_id":  int(f["product_id"]),
    }
    if not out["first_name"] or not out["last_name"]:
        raise ValueError("name required")
    if out["gender"] not in ("M", "F"):
        raise ValueError("sex must be M or F")

    features = {}
    for name in FEATURE_ORDER:
        if name not in f:
            raise KeyError(name)
        try:
            features[name] = float(f[name])
        except ValueError:
            raise ValueError(f"feature {name} must be numeric")
    out["features"] = features
    return out
