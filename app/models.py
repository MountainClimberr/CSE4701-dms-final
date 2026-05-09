"""
SQLAlchemy ORM. Models match the Part 2/3 T-SQL schema (schema.sql).
Identity columns map as autoincrement integer PKs; SQLAlchemy hands the
value back after flush().
"""
from sqlalchemy import (
    Column, BigInteger, Integer, Numeric, String, Date, DateTime,
    CHAR, ForeignKey, Text
)
from sqlalchemy.orm import relationship, declarative_base

Base = declarative_base()

# T-SQL uses BIGINT IDENTITY for PKs. SQLite only autoincrements its
# native INTEGER type, so we declare a portable identity type.
BigIntId = BigInteger().with_variant(Integer, "sqlite")


class Customer(Base):
    __tablename__ = "CUSTOMER"
    customer_id        = Column(BigIntId, primary_key=True, autoincrement=True)
    external_member_id = Column(String(64))
    first_name         = Column(String(128), nullable=False)
    last_name          = Column(String(128), nullable=False)
    email              = Column(String(255))
    phone              = Column(String(32))
    dob                = Column(Date)
    gender             = Column(CHAR(1))
    address_line1      = Column(String(255))
    address_line2      = Column(String(255))
    city               = Column(String(128))
    state_code         = Column(CHAR(2))
    postal_code        = Column(String(16))
    country_code       = Column(CHAR(2))
    ssn_last4          = Column(CHAR(4))
    source_system      = Column(String(64))

    health_signals = relationship("CustomerHealthSignal", back_populates="customer")


class ExternalDataset(Base):
    __tablename__ = "EXTERNAL_DATASET"
    dataset_id          = Column(BigIntId, primary_key=True, autoincrement=True)
    dataset_code        = Column(String(64), unique=True, nullable=False)
    dataset_name        = Column(String(255), nullable=False)
    source_organization = Column(String(128), nullable=False)
    source_url          = Column(String(1024))
    data_format         = Column(String(32), nullable=False)
    refresh_frequency   = Column(String(32))
    license             = Column(String(128))
    lake_zone           = Column(String(16), nullable=False)
    lake_path           = Column(String(1024))
    schema_json         = Column(Text)
    description         = Column(Text)
    first_ingested_at   = Column(DateTime)
    last_ingested_at    = Column(DateTime)


class CustomerHealthSignal(Base):
    __tablename__ = "CUSTOMER_HEALTH_SIGNAL"
    signal_id        = Column(BigIntId, primary_key=True, autoincrement=True)
    customer_id      = Column(BigIntId, ForeignKey("CUSTOMER.customer_id"), nullable=False)
    dataset_id       = Column(BigIntId, ForeignKey("EXTERNAL_DATASET.dataset_id"), nullable=False)
    signal_type      = Column(String(64), nullable=False)
    signal_code      = Column(String(64))
    value_numeric    = Column(Numeric(18, 6))
    value_text       = Column(String(512))
    as_of_date       = Column(Date, nullable=False)
    confidence_score = Column(Numeric(5, 4))
    payload_json     = Column(Text)
    lake_path        = Column(String(1024))

    customer = relationship("Customer", back_populates="health_signals")


class Product(Base):
    __tablename__ = "PRODUCT"
    product_id        = Column(BigIntId, primary_key=True, autoincrement=True)
    product_code      = Column(String(32), unique=True, nullable=False)
    product_name      = Column(String(255), nullable=False)
    product_line_code = Column(String(32), nullable=False)
    description       = Column(Text)
    launch_date       = Column(Date)
    retirement_date   = Column(Date)


class RateBook(Base):
    __tablename__ = "RATE_BOOK"
    rate_book_id     = Column(BigIntId, primary_key=True, autoincrement=True)
    product_id       = Column(BigIntId, ForeignKey("PRODUCT.product_id"), nullable=False)
    version_number   = Column(Integer, nullable=False)
    effective_from   = Column(Date, nullable=False)
    effective_to     = Column(Date)
    base_rate        = Column(Numeric(12, 4), nullable=False)
    risk_factor_json = Column(Text)


class Quote(Base):
    """Part 4 only. Created by sql/quote_table.sql."""
    __tablename__ = "QUOTE"
    quote_id          = Column(BigIntId, primary_key=True, autoincrement=True)
    customer_id       = Column(BigIntId, ForeignKey("CUSTOMER.customer_id"), nullable=False)
    product_id        = Column(BigIntId, ForeignKey("PRODUCT.product_id"), nullable=False)
    rate_book_id      = Column(BigIntId, ForeignKey("RATE_BOOK.rate_book_id"), nullable=False)
    base_rate         = Column(Numeric(12, 4), nullable=False)
    risk_score        = Column(Numeric(6, 4), nullable=False)
    risk_band         = Column(String(20), nullable=False)
    estimated_premium = Column(Numeric(12, 2), nullable=False)
    quote_date        = Column(DateTime, nullable=False)
    model_version     = Column(String(50), nullable=False)
