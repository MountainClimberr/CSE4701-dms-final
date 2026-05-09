# CSE4701 Final Project Part 4

Flask app that takes a customer's BRFSS health survey, scores diabetes
risk with the model from Part 3, and writes a quote row to Azure SQL.

## Files

- `app/` - Flask app (routes, models, scoring, retrain, workflow)
- `templates/` - HTML pages
- `sql/` - schema.sql (Part 2), quote_table.sql, seed.sql
- `ml_output/` - trained model pickle + metrics
- `screenshots/` - screenshots used in the report
- `brfss_train.py` - training script (used by retrain)
- `run.py` - entry point
- `AZURE_SETUP.md` - how to set up the Azure SQL DB

## Run it

```bash
pip install Flask SQLAlchemy numpy pyodbc pandas matplotlib
# apply schema.sql, quote_table.sql, seed.sql against your DB
$env:DB_CONN = "mssql+pyodbc://USER:PWD@SERVER.database.windows.net:1433/DB?driver=ODBC+Driver+18+for+SQL+Server"
python run.py
# open http://127.0.0.1:5000
```

If `DB_CONN` is not set, the app uses a local SQLite file (`dev.db`).

## What the app does

1. Customer fills out the quote form (21 BRFSS features)
2. App writes a CUSTOMER row, 21 BRFSS_RESPONSE rows, and a RISK_SCORE row
3. App runs the logistic regression on the features
4. App looks up the active rate book and computes a risk-adjusted premium
5. App writes a QUOTE row and shows the result

## Retraining

The app counts BRFSS_RESPONSE rows on every request. When the count grows
by more than 1000 since the last training, a background thread retrains
the model and hot-swaps the pickle. There is also a "Force retrain now"
button on `/admin`.
