-- DMS Project Part 2 - Extended Logical Schema

-- ---------- Clean up if rerun (development convenience only) ------------
IF OBJECT_ID('dbo.CUSTOMER_HEALTH_SIGNAL','U') IS NOT NULL DROP TABLE dbo.CUSTOMER_HEALTH_SIGNAL;
IF OBJECT_ID('dbo.DOCUMENT_REF','U')           IS NOT NULL DROP TABLE dbo.DOCUMENT_REF;
IF OBJECT_ID('dbo.EXTERNAL_DATASET','U')       IS NOT NULL DROP TABLE dbo.EXTERNAL_DATASET;
IF OBJECT_ID('dbo.CLAIM_LINE','U')             IS NOT NULL DROP TABLE dbo.CLAIM_LINE;
IF OBJECT_ID('dbo.CLAIM','U')                  IS NOT NULL DROP TABLE dbo.CLAIM;
IF OBJECT_ID('dbo.CUSTOMER_CONTRACT_BENEFIT','U') IS NOT NULL DROP TABLE dbo.CUSTOMER_CONTRACT_BENEFIT;
IF OBJECT_ID('dbo.CUSTOMER_CONTRACT','U')      IS NOT NULL DROP TABLE dbo.CUSTOMER_CONTRACT;
IF OBJECT_ID('dbo.CUSTOMER_RELATIONSHIP','U')  IS NOT NULL DROP TABLE dbo.CUSTOMER_RELATIONSHIP;
IF OBJECT_ID('dbo.CONTRACT_PREMIUM','U')       IS NOT NULL DROP TABLE dbo.CONTRACT_PREMIUM;
IF OBJECT_ID('dbo.CONTRACT','U')               IS NOT NULL DROP TABLE dbo.CONTRACT;
IF OBJECT_ID('dbo.MANAGER_CONTRACT','U')       IS NOT NULL DROP TABLE dbo.MANAGER_CONTRACT;
IF OBJECT_ID('dbo.ACCOUNT_ADMIN','U')          IS NOT NULL DROP TABLE dbo.ACCOUNT_ADMIN;
IF OBJECT_ID('dbo.ACCOUNT_MEMBER','U')         IS NOT NULL DROP TABLE dbo.ACCOUNT_MEMBER;
IF OBJECT_ID('dbo.ACCOUNT_ALIAS','U')          IS NOT NULL DROP TABLE dbo.ACCOUNT_ALIAS;
IF OBJECT_ID('dbo.RATE_BOOK','U')              IS NOT NULL DROP TABLE dbo.RATE_BOOK;
IF OBJECT_ID('dbo.PRODUCT','U')                IS NOT NULL DROP TABLE dbo.PRODUCT;
IF OBJECT_ID('dbo.DIAGNOSIS_CODE','U')         IS NOT NULL DROP TABLE dbo.DIAGNOSIS_CODE;
IF OBJECT_ID('dbo.PROVIDER','U')               IS NOT NULL DROP TABLE dbo.PROVIDER;
IF OBJECT_ID('dbo.ASSOCIATE','U')              IS NOT NULL DROP TABLE dbo.ASSOCIATE;
IF OBJECT_ID('dbo.CUSTOMER','U')               IS NOT NULL DROP TABLE dbo.CUSTOMER;
IF OBJECT_ID('dbo.ACCOUNT','U')                IS NOT NULL DROP TABLE dbo.ACCOUNT;
IF OBJECT_ID('dbo.LKP_BENEFIT_TYPE','U')       IS NOT NULL DROP TABLE dbo.LKP_BENEFIT_TYPE;
IF OBJECT_ID('dbo.LKP_RELATIONSHIP_TYPE','U')  IS NOT NULL DROP TABLE dbo.LKP_RELATIONSHIP_TYPE;
IF OBJECT_ID('dbo.LKP_BILLING_FREQUENCY','U')  IS NOT NULL DROP TABLE dbo.LKP_BILLING_FREQUENCY;
IF OBJECT_ID('dbo.LKP_ROLE_TYPE','U')          IS NOT NULL DROP TABLE dbo.LKP_ROLE_TYPE;
IF OBJECT_ID('dbo.LKP_CLAIM_STATUS','U')       IS NOT NULL DROP TABLE dbo.LKP_CLAIM_STATUS;
IF OBJECT_ID('dbo.LKP_COMPANY_TYPE','U')       IS NOT NULL DROP TABLE dbo.LKP_COMPANY_TYPE;
IF OBJECT_ID('dbo.LKP_CHRONIC_CATEGORY','U')   IS NOT NULL DROP TABLE dbo.LKP_CHRONIC_CATEGORY;
IF OBJECT_ID('dbo.LKP_PRODUCT_LINE','U')       IS NOT NULL DROP TABLE dbo.LKP_PRODUCT_LINE;
GO

-- SECTION 1 - LOOKUP TABLES (type normalization)

CREATE TABLE dbo.LKP_ROLE_TYPE (
    role_type_code     VARCHAR(32)   NOT NULL PRIMARY KEY,
    description        NVARCHAR(255) NOT NULL,
    applies_to         VARCHAR(32)   NOT NULL,
    is_active          BIT           NOT NULL DEFAULT 1,
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.LKP_BENEFIT_TYPE (
    benefit_type_code  VARCHAR(32)   NOT NULL PRIMARY KEY,
    description        NVARCHAR(255) NOT NULL,
    is_chronic_related BIT           NOT NULL DEFAULT 0,
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.LKP_RELATIONSHIP_TYPE (
    relationship_code  VARCHAR(32)   NOT NULL PRIMARY KEY,
    description        NVARCHAR(255) NOT NULL,
    is_family          BIT           NOT NULL DEFAULT 0,
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.LKP_BILLING_FREQUENCY (
    frequency_code     VARCHAR(16)   NOT NULL PRIMARY KEY,
    description        NVARCHAR(64)  NOT NULL,
    periods_per_year   TINYINT       NOT NULL,
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.LKP_CLAIM_STATUS (
    claim_status_code  VARCHAR(16)   NOT NULL PRIMARY KEY,
    description        NVARCHAR(128) NOT NULL,
    is_terminal        BIT           NOT NULL DEFAULT 0,
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.LKP_COMPANY_TYPE (
    company_type_code  VARCHAR(16)   NOT NULL PRIMARY KEY,
    description        NVARCHAR(128) NOT NULL,
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.LKP_CHRONIC_CATEGORY (
    chronic_category_code VARCHAR(32) NOT NULL PRIMARY KEY,
    description           NVARCHAR(255) NOT NULL,
    -- Based on the Part 2 PDF's chronic-disease taxonomy:
    -- Cardiovascular, Diabetes, Tumor, Hyperlipemia, Obesity, Respiratory
    created_at            DATETIME2   NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.LKP_PRODUCT_LINE (
    product_line_code  VARCHAR(32)   NOT NULL PRIMARY KEY,
    description        NVARCHAR(255) NOT NULL,
    -- From support material legend: Surety, Management Liability, Enterprise,
    -- Claims, Business Unit. Extended to include health lines for Part 2.
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

-- SECTION 2 - CORE ENTITIES (from Part 1, normalized and extended)

-- ACCOUNT
CREATE TABLE dbo.ACCOUNT (
    account_id           BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    company_code         VARCHAR(32)   NOT NULL,
    account_name         NVARCHAR(255) NOT NULL,
    address              NVARCHAR(512) NULL,
    company_type_code    VARCHAR(16)   NULL,
    parent_account_id    BIGINT        NULL,
    billing_account_id   BIGINT        NULL,
    source_system        VARCHAR(64)   NULL,
    created_at           DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at           DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_ACCOUNT_company_code UNIQUE (company_code, account_name),
    CONSTRAINT FK_ACCOUNT_parent        FOREIGN KEY (parent_account_id)   REFERENCES dbo.ACCOUNT(account_id),
    CONSTRAINT FK_ACCOUNT_billing       FOREIGN KEY (billing_account_id)  REFERENCES dbo.ACCOUNT(account_id),
    CONSTRAINT FK_ACCOUNT_company_type  FOREIGN KEY (company_type_code)   REFERENCES dbo.LKP_COMPANY_TYPE(company_type_code)
);
CREATE INDEX IX_ACCOUNT_parent  ON dbo.ACCOUNT(parent_account_id);
CREATE INDEX IX_ACCOUNT_billing ON dbo.ACCOUNT(billing_account_id);
GO

-- ACCOUNT_ALIAS
CREATE TABLE dbo.ACCOUNT_ALIAS (
    account_alias_id       BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    account_id             BIGINT        NOT NULL,
    source_system          VARCHAR(64)   NOT NULL,
    original_account_name  NVARCHAR(255) NOT NULL,
    alias_reason           NVARCHAR(512) NULL,
    raw_payload            NVARCHAR(MAX) NULL,
    ingested_at            DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ACCT_ALIAS_account FOREIGN KEY (account_id) REFERENCES dbo.ACCOUNT(account_id),
    CONSTRAINT CK_ACCT_ALIAS_payload CHECK (raw_payload IS NULL OR ISJSON(raw_payload) = 1)
);
GO

-- CUSTOMER
CREATE TABLE dbo.CUSTOMER (
    customer_id          BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    external_member_id   VARCHAR(64)   NULL,
    first_name           NVARCHAR(128) NOT NULL,
    last_name            NVARCHAR(128) NOT NULL,
    email                NVARCHAR(255) NULL,
    phone                VARCHAR(32)   NULL,
    dob                  DATE          NULL,
    gender               CHAR(1)       NULL,
    address_line1        NVARCHAR(255) NULL,
    address_line2        NVARCHAR(255) NULL,
    city                 NVARCHAR(128) NULL,
    state_code           CHAR(2)       NULL,
    postal_code          VARCHAR(16)   NULL,
    country_code         CHAR(2)       NULL DEFAULT 'US',
    ssn_last4            CHAR(4)       NULL,
    source_system        VARCHAR(64)   NULL,
    created_at           DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at           DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT CK_CUSTOMER_gender CHECK (gender IS NULL OR gender IN ('M','F','U'))
);
CREATE INDEX IX_CUSTOMER_external_id ON dbo.CUSTOMER(external_member_id);
CREATE INDEX IX_CUSTOMER_postal      ON dbo.CUSTOMER(postal_code);
GO

-- ASSOCIATE
CREATE TABLE dbo.ASSOCIATE (
    associate_id            BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    reporting_associate_id  BIGINT        NULL,
    first_name              NVARCHAR(128) NOT NULL,
    last_name               NVARCHAR(128) NOT NULL,
    email                   NVARCHAR(255) NULL,
    phone                   VARCHAR(32)   NULL,
    hire_date               DATE          NULL,
    created_at              DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at              DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ASSOCIATE_reporting FOREIGN KEY (reporting_associate_id)
        REFERENCES dbo.ASSOCIATE(associate_id)
);
CREATE INDEX IX_ASSOCIATE_reporting ON dbo.ASSOCIATE(reporting_associate_id);
GO

-- ACCOUNT_MEMBER
CREATE TABLE dbo.ACCOUNT_MEMBER (
    account_member_id BIGINT       NOT NULL PRIMARY KEY IDENTITY(1,1),
    account_id        BIGINT       NOT NULL,
    customer_id       BIGINT       NOT NULL,
    member_role_code  VARCHAR(32)  NOT NULL,
    effective_from    DATE         NOT NULL DEFAULT CAST(SYSUTCDATETIME() AS DATE),
    effective_to      DATE         NULL,
    created_at        DATETIME2    NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at        DATETIME2    NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ACCT_MEM_account  FOREIGN KEY (account_id)       REFERENCES dbo.ACCOUNT(account_id),
    CONSTRAINT FK_ACCT_MEM_customer FOREIGN KEY (customer_id)      REFERENCES dbo.CUSTOMER(customer_id),
    CONSTRAINT FK_ACCT_MEM_role     FOREIGN KEY (member_role_code) REFERENCES dbo.LKP_ROLE_TYPE(role_type_code),
    CONSTRAINT CK_ACCT_MEM_dates    CHECK (effective_to IS NULL OR effective_to >= effective_from)
);
CREATE INDEX IX_ACCT_MEM_account  ON dbo.ACCOUNT_MEMBER(account_id);
CREATE INDEX IX_ACCT_MEM_customer ON dbo.ACCOUNT_MEMBER(customer_id);
GO

-- ACCOUNT_ADMIN
CREATE TABLE dbo.ACCOUNT_ADMIN (
    account_admin_id BIGINT       NOT NULL PRIMARY KEY IDENTITY(1,1),
    account_id       BIGINT       NOT NULL,
    associate_id     BIGINT       NOT NULL,
    role_type_code   VARCHAR(32)  NOT NULL,
    effective_from   DATE         NOT NULL DEFAULT CAST(SYSUTCDATETIME() AS DATE),
    effective_to     DATE         NULL,
    created_at       DATETIME2    NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at       DATETIME2    NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ACCT_ADM_account   FOREIGN KEY (account_id)     REFERENCES dbo.ACCOUNT(account_id),
    CONSTRAINT FK_ACCT_ADM_associate FOREIGN KEY (associate_id)   REFERENCES dbo.ASSOCIATE(associate_id),
    CONSTRAINT FK_ACCT_ADM_role      FOREIGN KEY (role_type_code) REFERENCES dbo.LKP_ROLE_TYPE(role_type_code),
    CONSTRAINT CK_ACCT_ADM_dates     CHECK (effective_to IS NULL OR effective_to >= effective_from)
);
GO

-- MANAGER_CONTRACT
CREATE TABLE dbo.MANAGER_CONTRACT (
    manager_contract_id BIGINT       NOT NULL PRIMARY KEY IDENTITY(1,1),
    account_id          BIGINT       NOT NULL,
    associate_id        BIGINT       NOT NULL,
    role_type_code      VARCHAR(32)  NOT NULL,
    writing_number      VARCHAR(32)  NULL,
    sit_code            VARCHAR(32)  NULL,
    effective_from      DATE         NOT NULL DEFAULT CAST(SYSUTCDATETIME() AS DATE),
    effective_to        DATE         NULL,
    created_at          DATETIME2    NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at          DATETIME2    NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_MGR_CON_account   FOREIGN KEY (account_id)     REFERENCES dbo.ACCOUNT(account_id),
    CONSTRAINT FK_MGR_CON_associate FOREIGN KEY (associate_id)   REFERENCES dbo.ASSOCIATE(associate_id),
    CONSTRAINT FK_MGR_CON_role      FOREIGN KEY (role_type_code) REFERENCES dbo.LKP_ROLE_TYPE(role_type_code)
);
CREATE INDEX IX_MGR_CON_account   ON dbo.MANAGER_CONTRACT(account_id);
CREATE INDEX IX_MGR_CON_associate ON dbo.MANAGER_CONTRACT(associate_id);
GO

-- SECTION 3 - NEW STRUCTURED EXTENSIONS

-- PRODUCT
CREATE TABLE dbo.PRODUCT (
    product_id         BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    product_code       VARCHAR(32)   NOT NULL UNIQUE,
    product_name       NVARCHAR(255) NOT NULL,
    product_line_code  VARCHAR(32)   NOT NULL,
    description        NVARCHAR(MAX) NULL,
    launch_date        DATE          NULL,
    retirement_date    DATE          NULL,
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_PRODUCT_line FOREIGN KEY (product_line_code)
        REFERENCES dbo.LKP_PRODUCT_LINE(product_line_code)
);
GO

-- RATE_BOOK
CREATE TABLE dbo.RATE_BOOK (
    rate_book_id       BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    product_id         BIGINT        NOT NULL,
    version_number     INT           NOT NULL,
    effective_from     DATE          NOT NULL,
    effective_to       DATE          NULL,
    base_rate          DECIMAL(12,4) NOT NULL,
    risk_factor_json   NVARCHAR(MAX) NULL,
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_RATE_BOOK_product FOREIGN KEY (product_id) REFERENCES dbo.PRODUCT(product_id),
    CONSTRAINT UQ_RATE_BOOK_version UNIQUE (product_id, version_number),
    CONSTRAINT CK_RATE_BOOK_json    CHECK (risk_factor_json IS NULL OR ISJSON(risk_factor_json) = 1),
    CONSTRAINT CK_RATE_BOOK_dates   CHECK (effective_to IS NULL OR effective_to >= effective_from)
);
GO

-- PROVIDER
CREATE TABLE dbo.PROVIDER (
    provider_id        BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    provider_npi       CHAR(10)      NULL UNIQUE,
    provider_name      NVARCHAR(255) NOT NULL,
    specialty          NVARCHAR(128) NULL,
    address_line1      NVARCHAR(255) NULL,
    city               NVARCHAR(128) NULL,
    state_code         CHAR(2)       NULL,
    postal_code        VARCHAR(16)   NULL,
    phone              VARCHAR(32)   NULL,
    created_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at         DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

-- DIAGNOSIS_CODE
CREATE TABLE dbo.DIAGNOSIS_CODE (
    diagnosis_code_id     BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    icd_code              VARCHAR(16)   NOT NULL,
    icd_version           VARCHAR(8)    NOT NULL DEFAULT 'ICD-10',
    description           NVARCHAR(512) NOT NULL,
    is_chronic            BIT           NOT NULL DEFAULT 0,
    chronic_category_code VARCHAR(32)   NULL,
    created_at            DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_DX_code UNIQUE (icd_code, icd_version),
    CONSTRAINT FK_DX_chronic_cat FOREIGN KEY (chronic_category_code)
        REFERENCES dbo.LKP_CHRONIC_CATEGORY(chronic_category_code)
);
CREATE INDEX IX_DX_chronic ON dbo.DIAGNOSIS_CODE(is_chronic) WHERE is_chronic = 1;
GO

-- CONTRACT
CREATE TABLE dbo.CONTRACT (
    contract_id       BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    account_id        BIGINT        NOT NULL,
    product_id        BIGINT        NOT NULL,
    policy_number     VARCHAR(32)   NOT NULL UNIQUE,
    effective_date    DATE          NOT NULL,
    termination_date  DATE          NULL,
    coverage_amount   DECIMAL(14,2) NULL,
    deductible_amount DECIMAL(12,2) NULL,
    status            VARCHAR(16)   NOT NULL DEFAULT 'ACTIVE',
    created_at        DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at        DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_CONTRACT_account FOREIGN KEY (account_id) REFERENCES dbo.ACCOUNT(account_id),
    CONSTRAINT FK_CONTRACT_product FOREIGN KEY (product_id) REFERENCES dbo.PRODUCT(product_id),
    CONSTRAINT CK_CONTRACT_dates   CHECK (termination_date IS NULL OR termination_date >= effective_date)
);
CREATE INDEX IX_CONTRACT_account ON dbo.CONTRACT(account_id);
CREATE INDEX IX_CONTRACT_product ON dbo.CONTRACT(product_id);
GO

-- CONTRACT_PREMIUM
CREATE TABLE dbo.CONTRACT_PREMIUM (
    contract_premium_id BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    contract_id         BIGINT        NOT NULL,
    premium_amount      DECIMAL(12,2) NOT NULL,
    frequency_code      VARCHAR(16)   NOT NULL,
    premium_date        DATE          NOT NULL,
    due_date            DATE          NULL,
    paid_date           DATE          NULL,
    payment_status      VARCHAR(16)   NOT NULL DEFAULT 'PENDING',
    created_at          DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at          DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_PREMIUM_contract  FOREIGN KEY (contract_id)    REFERENCES dbo.CONTRACT(contract_id),
    CONSTRAINT FK_PREMIUM_frequency FOREIGN KEY (frequency_code) REFERENCES dbo.LKP_BILLING_FREQUENCY(frequency_code)
);
CREATE INDEX IX_PREMIUM_contract ON dbo.CONTRACT_PREMIUM(contract_id);
GO

-- CUSTOMER_CONTRACT (bridge)
CREATE TABLE dbo.CUSTOMER_CONTRACT (
    customer_contract_id BIGINT      NOT NULL PRIMARY KEY IDENTITY(1,1),
    customer_id          BIGINT      NOT NULL,
    contract_id          BIGINT      NOT NULL,
    role_type_code       VARCHAR(32) NOT NULL,
    effective_from       DATE        NOT NULL DEFAULT CAST(SYSUTCDATETIME() AS DATE),
    effective_to         DATE        NULL,
    created_at           DATETIME2   NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at           DATETIME2   NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_CUS_CON_customer FOREIGN KEY (customer_id)    REFERENCES dbo.CUSTOMER(customer_id),
    CONSTRAINT FK_CUS_CON_contract FOREIGN KEY (contract_id)    REFERENCES dbo.CONTRACT(contract_id),
    CONSTRAINT FK_CUS_CON_role     FOREIGN KEY (role_type_code) REFERENCES dbo.LKP_ROLE_TYPE(role_type_code),
    CONSTRAINT UQ_CUS_CON_triple   UNIQUE (customer_id, contract_id, role_type_code)
);
CREATE INDEX IX_CUS_CON_customer ON dbo.CUSTOMER_CONTRACT(customer_id);
CREATE INDEX IX_CUS_CON_contract ON dbo.CUSTOMER_CONTRACT(contract_id);
GO

-- CUSTOMER_CONTRACT_BENEFIT
CREATE TABLE dbo.CUSTOMER_CONTRACT_BENEFIT (
    ccb_id               BIGINT      NOT NULL PRIMARY KEY IDENTITY(1,1),
    customer_contract_id BIGINT      NOT NULL,
    benefit_type_code    VARCHAR(32) NOT NULL,
    benefit_amount       DECIMAL(12,2) NULL,
    effective_from       DATE        NOT NULL DEFAULT CAST(SYSUTCDATETIME() AS DATE),
    effective_to         DATE        NULL,
    created_at           DATETIME2   NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at           DATETIME2   NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_CCB_customer_contract FOREIGN KEY (customer_contract_id)
        REFERENCES dbo.CUSTOMER_CONTRACT(customer_contract_id),
    CONSTRAINT FK_CCB_benefit FOREIGN KEY (benefit_type_code)
        REFERENCES dbo.LKP_BENEFIT_TYPE(benefit_type_code)
);
GO

-- CUSTOMER_RELATIONSHIP
CREATE TABLE dbo.CUSTOMER_RELATIONSHIP (
    customer_rel_id     BIGINT       NOT NULL PRIMARY KEY IDENTITY(1,1),
    customer_id         BIGINT       NOT NULL,
    related_customer_id BIGINT       NOT NULL,
    relationship_code   VARCHAR(32)  NOT NULL,
    created_at          DATETIME2    NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_CUS_REL_customer     FOREIGN KEY (customer_id)         REFERENCES dbo.CUSTOMER(customer_id),
    CONSTRAINT FK_CUS_REL_related      FOREIGN KEY (related_customer_id) REFERENCES dbo.CUSTOMER(customer_id),
    CONSTRAINT FK_CUS_REL_type         FOREIGN KEY (relationship_code)   REFERENCES dbo.LKP_RELATIONSHIP_TYPE(relationship_code),
    CONSTRAINT CK_CUS_REL_nonself      CHECK (customer_id <> related_customer_id),
    CONSTRAINT UQ_CUS_REL_pair         UNIQUE (customer_id, related_customer_id, relationship_code)
);
GO

-- CLAIM
CREATE TABLE dbo.CLAIM (
    claim_id          BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    claim_number      VARCHAR(32)   NOT NULL UNIQUE,
    contract_id       BIGINT        NOT NULL,
    customer_id       BIGINT        NOT NULL,
    provider_id       BIGINT        NULL,
    service_date      DATE          NOT NULL,
    submitted_date    DATE          NULL,
    adjudicated_date  DATE          NULL,
    paid_date         DATE          NULL,
    claim_status_code VARCHAR(16)   NOT NULL,
    total_charged     DECIMAL(14,2) NULL,
    total_allowed     DECIMAL(14,2) NULL,
    total_paid        DECIMAL(14,2) NULL,
    created_at        DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at        DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_CLAIM_contract FOREIGN KEY (contract_id)       REFERENCES dbo.CONTRACT(contract_id),
    CONSTRAINT FK_CLAIM_customer FOREIGN KEY (customer_id)       REFERENCES dbo.CUSTOMER(customer_id),
    CONSTRAINT FK_CLAIM_provider FOREIGN KEY (provider_id)       REFERENCES dbo.PROVIDER(provider_id),
    CONSTRAINT FK_CLAIM_status   FOREIGN KEY (claim_status_code) REFERENCES dbo.LKP_CLAIM_STATUS(claim_status_code)
);
CREATE INDEX IX_CLAIM_contract ON dbo.CLAIM(contract_id);
CREATE INDEX IX_CLAIM_customer ON dbo.CLAIM(customer_id);
CREATE INDEX IX_CLAIM_service  ON dbo.CLAIM(service_date);
GO

-- CLAIM_LINE
CREATE TABLE dbo.CLAIM_LINE (
    claim_line_id     BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    claim_id          BIGINT        NOT NULL,
    line_number       INT           NOT NULL,
    diagnosis_code_id BIGINT        NULL,
    procedure_code    VARCHAR(16)   NULL,
    line_charged      DECIMAL(12,2) NULL,
    line_allowed      DECIMAL(12,2) NULL,
    line_paid         DECIMAL(12,2) NULL,
    created_at        DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_CL_LINE_claim     FOREIGN KEY (claim_id)          REFERENCES dbo.CLAIM(claim_id),
    CONSTRAINT FK_CL_LINE_diagnosis FOREIGN KEY (diagnosis_code_id) REFERENCES dbo.DIAGNOSIS_CODE(diagnosis_code_id),
    CONSTRAINT UQ_CL_LINE_number    UNIQUE (claim_id, line_number)
);
CREATE INDEX IX_CL_LINE_claim     ON dbo.CLAIM_LINE(claim_id);
CREATE INDEX IX_CL_LINE_diagnosis ON dbo.CLAIM_LINE(diagnosis_code_id);
GO

-- SECTION 4 - STRUCTURED <-> UNSTRUCTURED BRIDGE TABLES

-- EXTERNAL_DATASET
CREATE TABLE dbo.EXTERNAL_DATASET (
    dataset_id            BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    dataset_code          VARCHAR(64)   NOT NULL UNIQUE,
    dataset_name          NVARCHAR(255) NOT NULL,
    source_organization   NVARCHAR(128) NOT NULL,
    source_url            NVARCHAR(1024) NULL,
    data_format           VARCHAR(32)   NOT NULL,
    refresh_frequency     VARCHAR(32)   NULL,
    license               NVARCHAR(128) NULL,
    lake_zone             VARCHAR(16)   NOT NULL, -- BRONZE, SILVER, GOLD
    lake_path             NVARCHAR(1024) NULL,
    schema_json           NVARCHAR(MAX) NULL,
    description           NVARCHAR(MAX) NULL,
    first_ingested_at     DATETIME2     NULL,
    last_ingested_at      DATETIME2     NULL,
    created_at            DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at            DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT CK_EXT_DATASET_zone   CHECK (lake_zone IN ('BRONZE','SILVER','GOLD')),
    CONSTRAINT CK_EXT_DATASET_schema CHECK (schema_json IS NULL OR ISJSON(schema_json) = 1)
);
GO

-- CUSTOMER_HEALTH_SIGNAL
CREATE TABLE dbo.CUSTOMER_HEALTH_SIGNAL (
    signal_id         BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    customer_id       BIGINT        NOT NULL,
    dataset_id        BIGINT        NOT NULL,
    signal_type       VARCHAR(64)   NOT NULL, -- BRFSS_RESPONSE, WEARABLE_DAILY, RISK_SCORE, SDOH_INDEX
    signal_code       VARCHAR(64)   NULL, -- e.g., 'BMI', 'SMOKER_CURRENT', 'CVD_RISK_10YR'
    value_numeric     DECIMAL(18,6) NULL,
    value_text        NVARCHAR(512) NULL,
    as_of_date        DATE          NOT NULL,
    ingested_at       DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    confidence_score  DECIMAL(5,4)  NULL, -- 0.0000 - 1.0000
    payload_json      NVARCHAR(MAX) NULL, -- raw payload or feature vector
    lake_path         NVARCHAR(1024) NULL,
    CONSTRAINT FK_CHS_customer FOREIGN KEY (customer_id) REFERENCES dbo.CUSTOMER(customer_id),
    CONSTRAINT FK_CHS_dataset  FOREIGN KEY (dataset_id)  REFERENCES dbo.EXTERNAL_DATASET(dataset_id),
    CONSTRAINT CK_CHS_payload  CHECK (payload_json IS NULL OR ISJSON(payload_json) = 1),
    CONSTRAINT CK_CHS_conf     CHECK (confidence_score IS NULL OR (confidence_score >= 0 AND confidence_score <= 1))
);
CREATE INDEX IX_CHS_customer_date ON dbo.CUSTOMER_HEALTH_SIGNAL(customer_id, as_of_date);
CREATE INDEX IX_CHS_signal_type   ON dbo.CUSTOMER_HEALTH_SIGNAL(signal_type);
GO

-- DOCUMENT_REF
CREATE TABLE dbo.DOCUMENT_REF (
    document_id       BIGINT        NOT NULL PRIMARY KEY IDENTITY(1,1),
    entity_type       VARCHAR(32)   NOT NULL,
    entity_id         BIGINT        NOT NULL,
    document_type     VARCHAR(64)   NOT NULL, 
    content_hash      CHAR(64)      NULL,
    lake_path         NVARCHAR(1024) NOT NULL,
    mime_type         VARCHAR(64)   NULL,
    size_bytes        BIGINT        NULL,
    ingested_at       DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
    metadata_json     NVARCHAR(MAX) NULL,
    CONSTRAINT CK_DOC_REF_entity CHECK (entity_type IN ('ACCOUNT','CONTRACT','CLAIM','CUSTOMER','ASSOCIATE','PROVIDER')),
    CONSTRAINT CK_DOC_REF_json   CHECK (metadata_json IS NULL OR ISJSON(metadata_json) = 1)
);
CREATE INDEX IX_DOC_REF_entity ON dbo.DOCUMENT_REF(entity_type, entity_id);
GO

-- SECTION 5 - SEED DATA (minimal - to demonstrate the lookup pattern)

INSERT INTO dbo.LKP_COMPANY_TYPE (company_type_code, description) VALUES
    ('CORP',       'Corporation'),
    ('LLC',        'Limited Liability Company'),
    ('PARTNER',    'Partnership'),
    ('SOLE_PROP',  'Sole Proprietorship'),
    ('NONPROFIT',  'Non-Profit Organization'),
    ('GOVT',       'Government Entity');

INSERT INTO dbo.LKP_PRODUCT_LINE (product_line_code, description) VALUES
    ('SURETY',       'Surety Bonds'),
    ('MGMT_LIAB',    'Management Liability'),
    ('ENTERPRISE',   'Enterprise Lines'),
    ('LIFE',         'Life Insurance'),
    ('ACCIDENT_H',   'Accident and Health'),
    ('FSA',          'Flexible Spending Account'),
    ('HEALTH',       'Health / Medical');

INSERT INTO dbo.LKP_ROLE_TYPE (role_type_code, description, applies_to) VALUES
    ('OWNER',              'Policy owner',             'CUSTOMER_CONTRACT'),
    ('PAYER',              'Premium payer',            'CUSTOMER_CONTRACT'),
    ('INSURED',            'Insured individual',       'CUSTOMER_CONTRACT'),
    ('BENEFICIARY',        'Beneficiary',              'CUSTOMER_CONTRACT'),
    ('SERVICING_ASSOC',    'Servicing associate',      'MANAGER_CONTRACT'),
    ('ORIG_SERVICING',     'Original servicing',       'MANAGER_CONTRACT'),
    ('ASSISTING_ASSOC',    'Assisting associate',      'MANAGER_CONTRACT'),
    ('BROKER',             'Broker',                   'MANAGER_CONTRACT'),
    ('FSA_ADMIN',          'FSA administrator',        'ACCOUNT_ADMIN'),
    ('LIFE_ADMIN',         'Life product admin',       'ACCOUNT_ADMIN'),
    ('AH_ADMIN',           'A&H product admin',        'ACCOUNT_ADMIN'),
    ('EMPLOYEE',           'Employee member',          'ACCOUNT_MEMBER'),
    ('CONTRACTOR',         'Contractor member',        'ACCOUNT_MEMBER');

INSERT INTO dbo.LKP_BENEFIT_TYPE (benefit_type_code, description, is_chronic_related) VALUES
    ('BASIC_MEDICAL',   'Basic medical benefit',             0),
    ('DREAD_DISEASE',   'Dread-disease rider',               1),
    ('DIABETES_MGMT',   'Diabetes management program',       1),
    ('CARDIO_CARE',     'Cardiovascular care program',       1),
    ('WELLNESS',        'Wellness / preventive care',        1),
    ('ACCIDENT',        'Accident benefit',                  0),
    ('LIFE_DEATH',      'Life insurance death benefit',      0);

INSERT INTO dbo.LKP_RELATIONSHIP_TYPE (relationship_code, description, is_family) VALUES
    ('SPOUSE',     'Spouse',                    1),
    ('CHILD',      'Child',                     1),
    ('PARENT',     'Parent',                    1),
    ('SIBLING',    'Sibling',                   1),
    ('TRUST',      'Trust relationship',        0),
    ('GUARDIAN',   'Legal guardian',            0),
    ('DEPENDENT',  'Financial dependent',       1);

INSERT INTO dbo.LKP_BILLING_FREQUENCY (frequency_code, description, periods_per_year) VALUES
    ('ANNUAL',    'Annual',     1),
    ('SEMI',      'Semi-annual',2),
    ('QUARTERLY', 'Quarterly',  4),
    ('MONTHLY',   'Monthly',   12),
    ('WEEKLY',    'Weekly',    52);

INSERT INTO dbo.LKP_CLAIM_STATUS (claim_status_code, description, is_terminal) VALUES
    ('SUBMITTED',  'Submitted, pending adjudication', 0),
    ('IN_REVIEW',  'Under review',                    0),
    ('APPROVED',   'Approved, pending payment',       0),
    ('PAID',       'Paid',                            1),
    ('DENIED',     'Denied',                          1),
    ('APPEALED',   'Under appeal',                    0);

INSERT INTO dbo.LKP_CHRONIC_CATEGORY (chronic_category_code, description) VALUES
    ('CARDIO',       'Cardiovascular disease'),
    ('DIABETES',     'Diabetes'),
    ('TUMOR',        'Tumor / neoplasm'),
    ('HYPERLIPEMIA', 'Hyperlipemia'),
    ('OBESITY',      'Obesity'),
    ('RESPIRATORY',  'Chronic respiratory disease');
GO