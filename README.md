# SOHA Parts: Smart Automotive Logistics & Compatibility Engine

End-to-end normalized **MySQL 8.0 (InnoDB)** relational database system and live **Python / Streamlit** B2B ERP client developed for **Database Systems I (Fall 2026) — Lab 3 Final Project**.

## Repository Structure
- `/sql/01_schema_ddl.sql`: Normalized 11-table InnoDB schema, ISO 3779 VIN check constraints, `ON DELETE RESTRICT` foreign keys, `v_waybill_totals` dynamic view, `trg_prevent_waybill_delete` trigger, `usp_issue_waybill` stored procedure, and MySQL Event Scheduler.
- `/sql/02_data_seed.sql`: 85+ coherent seed records including low-stock concurrency edge cases.
- `/sql/03_business_queries.sql`: Advanced analytical & transactional queries (CTEs, Window Functions `RANK()` & `SUM() OVER`, `GROUP_CONCAT`, running totals, and `SELECT ... FOR UPDATE` row-level locking).
- `/app/app.py`: Live interactive Streamlit client connected directly to MySQL (`utf8mb4`).

## Local Setup & Execution Guide
1. **Deploy Database (MySQL 8.0):**
   - Open MySQL Workbench and execute `/sql/01_schema_ddl.sql` to create the `soha_parts` schema and programmable objects.
   - Execute `/sql/02_data_seed.sql` to populate the initial catalog, vehicles, customers, and orders.
2. **Install Python Dependencies:**
   ```bash
   pip install -r app/requirements.txt 

Configure & Run Streamlit Application:

Update DB_CONFIG credentials inside /app/app.py if needed (host, user, password).

Launch the live client:

```bash
streamlit run app/app.py