/*
================================================================================
PROJECT: Healthcare Revenue Cycle & Financial Performance Analysis (Synthea)
SCRIPT:  02_data_verification.sql
AUTHOR:  Muhammad Usama
PURPOSE: Verify table row counts, check foreign key integrity, audit claim
         statuses, and reconcile transaction ledger totals before KPI analysis.
================================================================================
*/

USE synthea_rcm;


-- ============================================================================
-- STEP 1: ROW COUNT AUDIT ACROSS ALL 7 CORE TABLES
-- ============================================================================
-- Findings:
--   All 7 core tables are populated with zero dropped records:
--     - payers:              10 rows
--     - organizations:       1,127 rows
--     - providers:           5,056 rows
--     - patients:            1,163 rows
--     - encounters:          61,459 rows (~53 visits per patient)
--     - claims:              117,889 rows (~1.9 claims per encounter)
--     - claims_transactions: 711,238 rows (~6 ledger entries per claim)
-- Hurdle & Fix:
--   payers initially showed 0 rows after recreating its schema in Script 01.
--   Re-running LOAD DATA LOCAL INFILE for payers.csv populated all 10 payers.

SELECT 'payers' AS table_name, COUNT(*) AS row_count FROM payers
UNION ALL SELECT 'organizations', COUNT(*) FROM organizations
UNION ALL SELECT 'providers', COUNT(*) FROM providers
UNION ALL SELECT 'patients', COUNT(*) FROM patients
UNION ALL SELECT 'encounters', COUNT(*) FROM encounters
UNION ALL SELECT 'claims', COUNT(*) FROM claims
UNION ALL SELECT 'claims_transactions', COUNT(*) FROM claims_transactions;


-- ============================================================================
-- STEP 2: INSURANCE PAYER LANDSCAPE CHECK
-- ============================================================================
-- Findings:
--   - Public payers cover the largest share of medical bills: Medicaid
--     ($119.9M covered vs. $7.5M uncovered) and Medicare ($36.2M covered vs.
--     $2.5M uncovered) pay ~93-94% of their enrollees' costs.
--   - Private payers (Aetna, Cigna, Anthem, Humana, UnitedHealthcare) collect
--     high premium revenue ($132M-$160M each) but operate as high-deductible
--     plans where uncovered patient costs ($39M-$45M) exceed insurer payouts
--     ($1.0M-$1.6M). Blue Cross Blue Shield is the exception ($34.7M covered).
--   - 60 patients fall under NO_INSURANCE, generating $321.2M in 100%
--     uncovered patient responsibility.

SELECT 
    Name, 
    Unique_Customers, 
    Amount_Covered, 
    Amount_Uncovered, 
    Revenue
FROM payers
ORDER BY Amount_Covered DESC;


-- ============================================================================
-- STEP 3: FOREIGN KEY INTEGRITY CHECK ON ENCOUNTERS
-- ============================================================================
-- Findings:
--   Out of 61,459 encounters, there are 0 missing Patient IDs, 0 missing
--   Payer IDs, and 0 missing Provider IDs. INNER JOINs between encounters and
--   dimension tables will not drop any clinical visits.

SELECT 
    COUNT(*) AS total_encounters,
    SUM(CASE WHEN Patient IS NULL OR Patient = '' THEN 1 ELSE 0 END) AS missing_patient,
    SUM(CASE WHEN Payer IS NULL OR Payer = '' THEN 1 ELSE 0 END) AS missing_payer,
    SUM(CASE WHEN Provider IS NULL OR Provider = '' THEN 1 ELSE 0 END) AS missing_provider
FROM encounters;


-- ============================================================================
-- STEP 4: CLAIM STATUS & OUTSTANDING BALANCE AUDIT
-- ============================================================================
-- Findings:
--   - 117,732 of 117,889 claims (99.87%) are CLOSED with $0.00 outstanding.
--   - Only 157 claims (0.13%) remain in BILLED status, representing open
--     claims generated near the end of the simulation window.

SELECT 
    Status1 AS primary_insurance_status,
    StatusP AS patient_status,
    COUNT(*) AS claim_count,
    SUM(Outstanding1) AS total_owed_by_primary_ins,
    SUM(OutstandingP) AS total_owed_by_patient
FROM claims
GROUP BY Status1, StatusP
ORDER BY claim_count DESC;


-- ============================================================================
-- STEP 5: TRANSACTION LEDGER RECONCILIATION BY TYPE
-- ============================================================================
-- Findings:
--   - Total CHARGES:      $206,901,374.78 (across 218,721 line items)
--   - Total PAYMENTS:     $207,482,352.15 (across 252,335 payment entries)
--   - Total ADJUSTMENTS:  $0.00 (Synthea's default adjustment_behavior is
--     'none', meaning no contractual write-offs occur in this simulation).
--   - TRANSFERIN ($64,710,269.64) equals TRANSFEROUT ($64,710,269.64) to the
--     exact cent across 120,091 rows, confirming clean balance transfers from
--     insurers to patient responsibility.
--   - Note: Total PAYMENTS exceed total CHARGES by $580,977.37, requiring a
--     reconciliation check against encounters.Total_Claim_Cost in Script 03.

SELECT 
    Type,
    COUNT(*) AS row_count,
    SUM(Amount) AS sum_amount,
    SUM(Payments) AS sum_payments,
    SUM(Adjustments) AS sum_adjustments,
    SUM(Transfers) AS sum_transfers
FROM claims_transactions
GROUP BY Type
ORDER BY row_count DESC;
