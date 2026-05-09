# Azure SQL setup

Steps to get the app connected to Azure SQL.

## 1. Allowlist your IP

Azure Portal -> your SQL Server -> Networking -> "Add your client IPv4
address" -> Save.

## 2. Make sure SQL auth is enabled

Portal -> SQL Server -> Settings -> Microsoft Entra ID -> uncheck
"Support only Microsoft Entra authentication" -> Save.

The Server admin username is on the server overview page. If you don't
remember the password, use "Reset password" at the top of the page.

## 3. Run the SQL files in order

In VS Code with the mssql extension, or with sqlcmd:

```
sql/schema.sql        (creates 29 tables)
sql/quote_table.sql   (creates the QUOTE table)
sql/seed.sql          (inserts the BRFSS dataset row, product, rate book)
```

## 4. Install the ODBC driver

```powershell
winget install Microsoft.MsSqlOdbcDriver18
```

## 5. Set the connection string and run

```powershell
$env:DB_CONN = "mssql+pyodbc://USER:PWD@SERVER.database.windows.net:1433/DB?driver=ODBC+Driver+18+for+SQL+Server"
python run.py
```

URL-encode the password if it has `@ : / ? # %`.
