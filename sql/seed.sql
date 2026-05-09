-- Seed data for the demo. Run after schema.sql and quote_table.sql.

IF NOT EXISTS (SELECT 1 FROM dbo.EXTERNAL_DATASET WHERE dataset_code='BRFSS_2015')
INSERT INTO dbo.EXTERNAL_DATASET
  (dataset_code, dataset_name, source_organization, source_url,
   data_format, refresh_frequency, license, lake_zone, lake_path,
   description, first_ingested_at, last_ingested_at)
VALUES
  ('BRFSS_2015',
   'BRFSS 2015 Diabetes Health Indicators',
   'Centers for Disease Control and Prevention',
   'https://www.cdc.gov/brfss/annual_data/annual_2015.html',
   'CSV', 'ANNUAL', 'Public Domain', 'GOLD',
   'datalake/curated/brfss/2015/diabetes_012.csv',
   'BRFSS 2015 health indicators.',
   SYSUTCDATETIME(), SYSUTCDATETIME());

IF NOT EXISTS (SELECT 1 FROM dbo.LKP_PRODUCT_LINE WHERE product_line_code='HEALTH')
INSERT INTO dbo.LKP_PRODUCT_LINE (product_line_code, description)
VALUES ('HEALTH','Individual health plan');

IF NOT EXISTS (SELECT 1 FROM dbo.PRODUCT WHERE product_code='HLTH-BASIC')
INSERT INTO dbo.PRODUCT
  (product_code, product_name, product_line_code, description, launch_date)
VALUES
  ('HLTH-BASIC','Basic Health Plan','HEALTH',
   'Health plan with risk-adjusted premium.',
   '2026-01-01');

IF NOT EXISTS (
    SELECT 1 FROM dbo.RATE_BOOK rb
    JOIN dbo.PRODUCT p ON p.product_id = rb.product_id
    WHERE p.product_code='HLTH-BASIC' AND rb.version_number = 1)
INSERT INTO dbo.RATE_BOOK
  (product_id, version_number, effective_from, effective_to,
   base_rate, risk_factor_json)
SELECT p.product_id, 1, '2026-01-01', NULL, 1200.0000,
   N'{"high_risk_load":1.30,"medium_risk_load":1.10,"low_risk_load":1.00}'
FROM dbo.PRODUCT p WHERE p.product_code='HLTH-BASIC';
GO
