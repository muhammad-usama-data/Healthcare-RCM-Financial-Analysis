/*
================================================================================
PROJECT: Healthcare Revenue Cycle & Financial Performance Analysis (Synthea)
SCRIPT:  03_rcm_kpi_analysis.sql
AUTHOR:  Muhammad Usama
PURPOSE: Measure top-level billed costs, insurance coverage rates, patient
         responsibility, care setting revenue, payment methods, top facilities,
         and clinical cost drivers.
================================================================================
*/

USE synthea_rcm;


-- ============================================================================
-- STEP 1: TOP-LEVEL FINANCIAL SUMMARY (ENCOUNTERS)
-- ============================================================================
-- Findings:
--   - Total Visits:                 61,459
--   - Total Base Encounter Cost:    $6,961,016.41 (2.73% of total billed cost)
--   - Total Billed Claim Cost:      $255,033,828.08
--   - Total Insurance Paid:         $63,530,758.42 (24.91% of total billed)
--   - Total Patient Responsibility: $191,503,069.66 (75.09% of total billed)
--   - Most billed charges come from line-item procedures, medications, and
--     services rather than base visit fees.

SELECT 
    COUNT(*) AS total_visits,
    SUM(Base_Encounter_Cost) AS total_base_cost,
    SUM(Total_Claim_Cost) AS total_billed_cost,
    SUM(Payer_Coverage) AS total_insurance_paid,
    SUM(Total_Claim_Cost - Payer_Coverage) AS total_patient_responsibility
FROM encounters;


-- ============================================================================
-- STEP 2: PAYER MIX & COVERAGE PERFORMANCE
-- ============================================================================
-- Findings:
--   - NO_INSURANCE generated the highest billed volume at $101,549,539.78
--     across 13,620 visits with 0.00% insurance coverage, accounting for over
--     half of all patient responsibility ($191.50M total).
--   - Government plans and Blue Cross Blue Shield paid the highest coverage
--     rates: Medicaid (94.06%), Dual Eligible (92.14%), Medicare (79.29%),
--     and Blue Cross Blue Shield (64.94%).
--   - Private commercial plans (Anthem, Aetna, Cigna Health, Humana,
--     UnitedHealthcare) billed between $13.85M and $16.34M each, but covered
--     between 0.01% and 0.05% of billed costs, leaving nearly the entire bill
--     to patients.

SELECT 
    p.Name AS payer_name,
    COUNT(e.Id) AS total_visits,
    SUM(e.Total_Claim_Cost) AS total_billed,
    SUM(e.Payer_Coverage) AS insurance_paid,
    SUM(e.Total_Claim_Cost - e.Payer_Coverage) AS patient_responsibility,
    ROUND(SUM(e.Payer_Coverage) / SUM(e.Total_Claim_Cost) * 100, 2) AS coverage_rate_pct
FROM encounters e
INNER JOIN payers p ON e.Payer = p.Id
GROUP BY p.Name
ORDER BY total_billed DESC;


-- ============================================================================
-- STEP 3: REVENUE & COST BY CARE SETTING
-- ============================================================================
-- Findings:
--   - Outpatient settings drove the majority of visits and billed dollars:
--     ambulatory ($131,292,859.61 across 20,124 visits; 32.74% visit share),
--     wellness ($45,900,358.66 across 24,038 visits; 39.11% visit share), and
--     outpatient ($30,641,731.90 across 10,837 visits; 17.63% visit share).
--   - Inpatient stays had the highest average cost per visit ($8,766.00 across
--     1,728 visits) and the lowest insurance coverage rate (14.89%).
--   - Emergency visits ranked second in average cost per visit ($7,926.41
--     across 2,168 visits) with a 23.48% coverage rate.

SELECT 
    EncounterClass AS care_setting,
    COUNT(*) AS total_visits,
    ROUND(COUNT(*) / (SELECT COUNT(*) FROM encounters) * 100, 2) AS visit_share_pct,
    SUM(Total_Claim_Cost) AS total_billed,
    ROUND(AVG(Total_Claim_Cost), 2) AS avg_cost_per_visit,
    SUM(Payer_Coverage) AS insurance_paid,
    ROUND(SUM(Payer_Coverage) / SUM(Total_Claim_Cost) * 100, 2) AS coverage_rate_pct
FROM encounters
GROUP BY EncounterClass
ORDER BY total_billed DESC;


-- ============================================================================
-- STEP 4: CASH COLLECTIONS BY PAYMENT METHOD
-- ============================================================================
-- Findings:
--   - Total collected across all 252,335 PAYMENT rows in claims_transactions
--     was $207,482,352.15.
--   - ECHECK (insurer electronic payments) accounted for $53,837,425.08
--     (25.95% of cash collected, averaging $965.47 per payment).
--   - Patient direct payment methods split the remaining cash almost evenly:
--     CC ($51,188,204.36; 24.67%), CASH ($50,744,546.30; 24.46%), and CHECK
--     ($48,749,276.41; 23.50%).
--   - COPAY transactions totaled $2,962,900.00 across 49,888 payments (1.43%
--     of cash collected, averaging $59.39 per payment).

SELECT 
    Method AS payment_method,
    COUNT(*) AS payment_count,
    SUM(Payments) AS total_collected,
    ROUND(SUM(Payments) / (SELECT SUM(Payments) FROM claims_transactions WHERE Type = 'PAYMENT') * 100, 2) AS share_of_cash_pct,
    ROUND(AVG(Payments), 2) AS avg_payment_amount
FROM claims_transactions
WHERE Type = 'PAYMENT'
GROUP BY Method
ORDER BY total_collected DESC;


-- ============================================================================
-- STEP 5A: TOP 10 REVENUE-GENERATING HEALTHCARE ORGANIZATIONS
-- ============================================================================
-- Findings:
--   - VA Boston Healthcare System Jamaica Plain Campus ($7,773,134.39 across
--     579 visits) and North Shore Medical Center ($7,717,062.34 across 1,477
--     visits) generated the highest total billed amounts.
--   - Insurance coverage rates varied widely among top facilities, from 76.91%
--     at Springfield Outpatient Clinic ($4,996,959.44 covered) down to 8.46%
--     at Saint Anne's Hospital ($627,399.03 covered).

SELECT 
    o.Name AS organization_name,
    o.City,
    COUNT(e.Id) AS total_visits,
    SUM(e.Total_Claim_Cost) AS total_billed,
    SUM(e.Payer_Coverage) AS insurance_paid,
    ROUND(SUM(e.Payer_Coverage) / SUM(e.Total_Claim_Cost) * 100, 2) AS coverage_rate_pct
FROM encounters e
INNER JOIN organizations o ON e.Organization = o.Id
GROUP BY o.Id, o.Name, o.City
ORDER BY total_billed DESC
LIMIT 10;


-- ============================================================================
-- STEP 5B: TOP 10 CLINICAL CONDITIONS DRIVING TOTAL BILLED COST
-- ============================================================================
-- Findings:
--   - Routine / Unspecified Encounters ($154,529,526.35 across 45,502 visits)
--     and Normal pregnancy ($77,973,855.89 across 3,931 visits) accounted for
--     the largest shares of total billed costs.
--   - Sepsis (disorder) had the highest average cost per visit at $112,588.68
--     across 40 visits ($4,503,547.01 total billed) with a 4.58% coverage rate.
--   - Among the top 10 conditions, Malignant tumor of colon (39.39%) and
--     Chronic congestive heart failure (37.31%) had the highest insurance
--     coverage rates.

SELECT 
    COALESCE(NULLIF(ReasonDescription, ''), 'Routine / Unspecified Encounter') AS clinical_reason,
    COUNT(*) AS total_visits,
    SUM(Total_Claim_Cost) AS total_billed,
    ROUND(AVG(Total_Claim_Cost), 2) AS avg_cost_per_visit,
    ROUND(SUM(Payer_Coverage) / SUM(Total_Claim_Cost) * 100, 2) AS coverage_rate_pct
FROM encounters
GROUP BY clinical_reason
ORDER BY total_billed DESC
LIMIT 10;
