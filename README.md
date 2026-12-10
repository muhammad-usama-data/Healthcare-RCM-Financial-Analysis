# Healthcare Revenue Cycle & Financial Performance Analysis (MySQL & Power BI)

## Project Background
This project examines the financial lifecycle of healthcare services using the **Synthea 1K Sample Synthetic Patient Records** dataset (`1,163` patients, `61,459` encounters, `117,889` claims, and `711,238` claim transactions).

The goal was to trace how clinical visits generate charges, how costs split between insurance payers and patients, how balances transfer across accounts, and how actual cash is collected—using **MySQL** for data ingestion, reconciliation, and Star Schema modeling, and **Power BI** for interactive reporting.

---

## Dashboard & Data Model

### 1. Executive RCM & Payer Mix Overview
![Executive RCM Overview](Executive%20RCM%20Overview.png)

### 2. Clinical Cost Drivers, Facility Performance & Cash Collections
![Clinical & Facility Insights](Clinical%20&%20Facility%20Insights.png)

### 3. Power BI Star Schema Model
![Star Schema Model](Star%20Schema%20Model.png)

---

## Project Workflow & Technical Execution

### 1. Data Ingestion (`01_synthea_rcm_loading.sql`)
- Created the `synthea_rcm` database and defined 7 core tables (`payers`, `organizations`, `providers`, `patients`, `encounters`, `claims`, and `claims_transactions`).
- Used `DECIMAL(15,2)` for all financial fields to prevent floating-point rounding errors.
- Imported raw CSV files via `LOAD DATA LOCAL INFILE` to handle the ~303 MB `claims_transactions.csv` file cleanly.

### 2. Data Verification & Ledger Reconciliation (`02_data_verification.sql`)
- Verified row counts across all 7 tables and confirmed zero missing foreign keys (`Patient`, `Payer`, `Provider`) across all `61,459` encounters.
- Audited claim statuses (`117,732` `CLOSED` claims vs. `157` open `BILLED` claims).
- Reconciled all `711,238` transaction ledger rows by type (`CHARGE`, `PAYMENT`, `TRANSFERIN`, `TRANSFEROUT`). Total `TRANSFERIN` (`$64,710,269.64`) matched `TRANSFEROUT` (`$64,710,269.64`) to the exact cent across `120,091` rows.

### 3. RCM KPI Analysis (`03_rcm_kpi_analysis.sql`)
- Evaluated billed volume, insurance coverage rates, and patient out-of-pocket responsibility across payers, care settings, payment channels, healthcare facilities, and clinical conditions.

### 4. Star Schema Views & Power BI Reporting (`04_powerbi_views.sql` & `Synthea RCM Analytics.pbix`)
- Built 3 Dimension views (`vw_dim_payers`, `vw_dim_organizations`, `vw_dim_patients`) and 2 Fact views (`vw_fact_encounters`, `vw_fact_payments`) in MySQL.
- Kept `Fact Encounters` (visit grain) and `Fact Payments` (payment transaction grain) separated in Power BI—linked through shared dimensions—to prevent double-counting when slicing across tables.
- Created a dedicated `_Measures` table in Power BI for core DAX calculations (`Total Visits`, `Total Billed`, `Insurance Paid`, `Patient Responsibility`, `Coverage Rate %`, `Total Cash Collected`, `Avg Cost per Visit`, and `Total Base Cost`).

---

## Key Findings

- **Line-Item Services Drive 97.27% of Billed Costs:** Across `61,459` visits, total billed charges reached **$255.03M**, while flat base encounter fees accounted for only **$6.96M (2.73%)**.
- **High Patient Out-of-Pocket Share (75.09%):** Insurance payers covered **$63.53M (24.91%)** of total billed costs, leaving **$191.50M (75.09%)** in patient responsibility.
- **Stark Coverage Differences by Payer Type:**
  - **Uninsured (`NO_INSURANCE`)** visits generated **$101.55M** across `13,620` encounters (`0.00%` coverage), representing over half of all patient out-of-pocket burden.
  - **Government plans** covered the highest shares: **Medicaid (94.06%)**, **Dual Eligible (92.14%)**, and **Medicare (79.29%)**, alongside **Blue Cross Blue Shield (64.94%)**.
  - **Private commercial plans** (Anthem, Aetna, Cigna Health, Humana, UnitedHealthcare) billed **$13.85M–$16.34M** each but covered **0.01%–0.05%** due to high annual deductibles.
- **Outpatient Volume vs. Inpatient Cost Exposure:**
  - **Ambulatory** (`$131.29M`; `32.74%` of visits) and **Wellness** (`$45.90M`; `39.11%` of visits) generated the largest share of total volume.
  - **Inpatient** admissions had the highest average cost per visit (**$8,766.00**) and the lowest insurance coverage rate (**14.89%**).
- **Cash Collection Channels & Clinical Drivers:**
  - Of **$207.48M** in collected cash (`252,335` payment rows), insurer electronic transfers (**ECHECK**) accounted for **$53.84M (25.95%)**, patient direct payments (**CC**, **CASH**, **CHECK**) totaled **$150.68M (72.63%)**, and upfront **COPAY** payments totaled **$2.96M (1.43%)**.
  - **Routine/Unspecified Encounters** (`$154.53M`) and **Normal Pregnancy** (`$77.97M`) accounted for the highest total spend, while **Sepsis** was the highest per-visit acute cost outlier at **$112,588.68** across `40` visits (`4.58%` coverage).

---

## Challenges Faced & How They Were Resolved

1. **Large Transaction File Crashing Spreadsheet Tools:** `claims_transactions.csv` (~303 MB, `711,238` rows) froze Excel and Notepad during initial inspection. I inspected file headers and sample transaction lifecycles via Windows PowerShell (`Get-Content`) and moved all data exploration into MySQL using `LOAD DATA LOCAL INFILE`.
2. **Schema Drift Between Dataset Version and Documentation:** The 2021 Synthea CSV release omitted `Ownership` in `payers.csv` and `Income` in `patients.csv`, and ended `providers.csv` with `Utilization` rather than `Encounters`/`Procedures`. Initial table creation against newer documentation shifted columns left by one position. I verified exact CSV headers, dropped the shifted tables, and rebuilt the schemas to match the actual files.
3. **Multi-Grain Double-Counting Risk:** Because a single encounter can generate multiple claims and multiple ledger entries (`CHARGE`, `PAYMENT`, `TRANSFERIN`, `TRANSFEROUT`), joining `encounters` directly to `claims_transactions` inflates billed totals. I isolated `Type = 'PAYMENT'` rows into `vw_fact_payments` and kept visit-level totals in `vw_fact_encounters`, linking both through shared Dimension views.
4. **Inconsistent Raw Column Names & Date Formats:** Raw CSVs used mixed naming conventions (`Id`, `Patient`, `PatientID`, `AppointmentID`) and ISO timestamp strings (`2019-04-12T14:30:00Z`). I standardized all keys to lowercase `snake_case`, parsed dates using `DATE(LEFT(..., 10))`, and converted blank `ReasonDescription` strings into `'Routine / Unspecified Encounter'` inside SQL views before loading into Power BI.

---

## Limitations & Healthcare Domain Context
- **Synthetic US Multi-Payer Simulation:** Synthea simulates a US insurance model. While US commercial deductible rules differ from direct out-of-pocket hospital billing in Pakistan, the underlying RCM metrics—payer coverage rates, uncovered exposure, care-setting revenue mix, and payment reconciliation—transfer directly to corporate panel and government health-card hospital operations.
- **No Contractual Adjustments:** Synthea's default `adjustment_behavior` is `none`, resulting in `$0.00` contractual adjustments in `claims_transactions`.
- **Medical vs. Pharmacy Claims Gap:** Total billed encounter costs in `encounters` (`$255.03M`) exceed line-item charges in `claims_transactions` (`$206.90M`) because outpatient medications prescribed during visits are tracked separately from medical claims.

---

## Data Source & Documentation
- Dataset: [Synthea Sample Data (1K CSV Archive)](https://mitre.org)
- Reference Documentation: [Synthea CSV File Data Dictionary](https://github.com) & [Synthea Claims, Payers, and Insurance Wiki](https://github.com)

