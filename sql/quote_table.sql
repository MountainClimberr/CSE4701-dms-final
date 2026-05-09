-- QUOTE table for Part 4. Run after schema.sql.

IF OBJECT_ID('dbo.QUOTE','U') IS NOT NULL DROP TABLE dbo.QUOTE;
GO

CREATE TABLE dbo.QUOTE (
    quote_id          BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    customer_id       BIGINT        NOT NULL
                        REFERENCES dbo.CUSTOMER(customer_id),
    product_id        BIGINT        NOT NULL
                        REFERENCES dbo.PRODUCT(product_id),
    rate_book_id      BIGINT        NOT NULL
                        REFERENCES dbo.RATE_BOOK(rate_book_id),
    base_rate         DECIMAL(12,4) NOT NULL,
    risk_score        DECIMAL(6,4)  NOT NULL,
    risk_band         VARCHAR(20)   NOT NULL
                        CHECK (risk_band IN ('LOW','MEDIUM','HIGH')),
    estimated_premium DECIMAL(12,2) NOT NULL,
    quote_date        DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    model_version     VARCHAR(50)   NOT NULL
);
GO

CREATE INDEX IX_QUOTE_date ON dbo.QUOTE (quote_date DESC)
    INCLUDE (risk_score, risk_band, estimated_premium, model_version);
GO

CREATE INDEX IX_QUOTE_customer ON dbo.QUOTE (customer_id, quote_date DESC);
GO
