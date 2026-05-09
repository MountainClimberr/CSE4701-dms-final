"""
Quote workflow. Mirrors workflow_quote.png (BPMN):
  Customer -> Quote service -> Risk scoring -> Rate book -> persist quote.
Single ORM transaction. If anything raises, the whole quote is rolled back.
"""
import json, logging
from datetime import date, datetime
from .models import (Customer, CustomerHealthSignal, ExternalDataset,
                     Product, RateBook, Quote)
from . import scoring

logger = logging.getLogger(__name__)


# ---------- task: persist or fetch customer ------------------------------
def upsert_customer(session, form):
    cust = (session.query(Customer)
            .filter_by(first_name=form["first_name"],
                       last_name=form["last_name"],
                       dob=form["dob"])
            .first())
    if cust:
        return cust
    cust = Customer(
        first_name  = form["first_name"],
        last_name   = form["last_name"],
        dob         = form["dob"],
        gender      = form["gender"],
        postal_code = form["postal_code"],
    )
    session.add(cust)
    session.flush()    # populates customer_id from IDENTITY
    return cust


# ---------- task: persist unstructured survey responses -----------------
def store_health_signals(session, customer_id, dataset_id, fmap):
    today = date.today()
    for code, val in fmap.items():
        session.add(CustomerHealthSignal(
            customer_id   = customer_id,
            dataset_id    = dataset_id,
            signal_type   = "BRFSS_RESPONSE",
            signal_code   = code,
            value_numeric = float(val),
            as_of_date    = today,
        ))
    session.flush()


# ---------- task: ML risk scoring ---------------------------------------
def compute_risk(fmap):
    prob, conf, band = scoring.score(fmap)
    return {"probability": prob, "confidence": conf, "band": band}


# ---------- task: persist derived risk score ----------------------------
def store_risk_score(session, customer_id, dataset_id, risk, model_version):
    session.add(CustomerHealthSignal(
        customer_id      = customer_id,
        dataset_id       = dataset_id,
        signal_type      = "RISK_SCORE",
        signal_code      = "CHRONIC_RISK_DIABETES_BRFSS",
        value_numeric    = risk["probability"],
        confidence_score = risk["confidence"],
        as_of_date       = date.today(),
        payload_json     = json.dumps({"model": model_version,
                                       "band":  risk["band"]}),
    ))
    session.flush()


# ---------- task: rate book lookup --------------------------------------
def active_rate_book(session, product_id):
    today = date.today()
    rb = (session.query(RateBook)
          .filter(RateBook.product_id == product_id)
          .filter(RateBook.effective_from <= today)
          .filter((RateBook.effective_to == None) |
                  (RateBook.effective_to >= today))
          .order_by(RateBook.version_number.desc())
          .first())
    if rb is None:
        raise ValueError(f"no active rate book for product {product_id}")
    return rb


# ---------- task: premium calc ------------------------------------------
DEFAULT_LOADS = {"high_risk_load":   1.30,
                 "medium_risk_load": 1.10,
                 "low_risk_load":    1.00}


def compute_premium(rate_book, risk):
    factors = DEFAULT_LOADS.copy()
    if rate_book.risk_factor_json:
        try:
            factors.update(json.loads(rate_book.risk_factor_json))
        except (TypeError, ValueError):
            pass
    if   risk["band"] == "HIGH":   mult = factors["high_risk_load"]
    elif risk["band"] == "MEDIUM": mult = factors["medium_risk_load"]
    else:                          mult = factors["low_risk_load"]
    return round(float(rate_book.base_rate) * mult, 2)


# ---------- task: persist quote -----------------------------------------
def persist_quote(session, customer, product_id, rate_book, risk, premium,
                  model_version):
    q = Quote(
        customer_id       = customer.customer_id,
        product_id        = product_id,
        rate_book_id      = rate_book.rate_book_id,
        base_rate         = rate_book.base_rate,
        risk_score        = risk["probability"],
        risk_band         = risk["band"],
        estimated_premium = premium,
        quote_date        = datetime.utcnow(),
        model_version     = model_version,
    )
    session.add(q)
    session.flush()
    return q


# ---------- orchestrator ------------------------------------------------
def run_quote_workflow(session, form, dataset_id, model_version):
    cust    = upsert_customer(session, form)
    fmap    = form["features"]
    store_health_signals(session, cust.customer_id, dataset_id, fmap)
    risk    = compute_risk(fmap)
    store_risk_score(session, cust.customer_id, dataset_id, risk,
                     model_version)
    rb      = active_rate_book(session, form["product_id"])
    premium = compute_premium(rb, risk)
    quote   = persist_quote(session, cust, form["product_id"], rb, risk,
                            premium, model_version)
    session.commit()
    return {
        "quote_id":   quote.quote_id,
        "customer":   f"{cust.first_name} {cust.last_name}",
        "product_id": form["product_id"],
        "rate_book":  rb.rate_book_id,
        "base_rate":  float(rb.base_rate),
        "risk_prob":  risk["probability"],
        "risk_band":  risk["band"],
        "premium":    premium,
        "quote_date": quote.quote_date.isoformat(),
        "model_ver":  model_version,
    }
