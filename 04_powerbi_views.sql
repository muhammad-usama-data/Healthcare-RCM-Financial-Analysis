/*
================================================================================
PROJECT: Healthcare Revenue Cycle & Financial Performance Analysis (Synthea)
SCRIPT:  04_powerbi_views.sql
AUTHOR:  Muhammad Usama
PURPOSE: Build clean Dimension and Fact views (Star Schema) in MySQL for direct
         ingestion into Power BI without double-counting.
================================================================================
*/




USE synthea_rcm;

-- ============================================================================
-- VIEW 1: DIMENSION - PAYERS (vw_dim_payers)
-- ============================================================================
-- What it does:
--   Exposes clean payer names and creates a 'payer_category' grouping
--   (Government, Private Commercial, Uninsured) for executive slicing.

CREATE OR REPLACE VIEW vw_dim_payers AS
SELECT 
    Id AS payer_id,
    Name AS payer_name,
    CASE 
        WHEN Name = 'NO_INSURANCE' THEN 'Uninsured (Self-Pay)'
        WHEN Name IN ('Medicare', 'Medicaid', 'Dual Eligible') THEN 'Government'
        ELSE 'Private Commercial'
    END AS payer_category
FROM payers;


-- ============================================================================
-- VIEW 2: DIMENSION - ORGANIZATIONS (vw_dim_organizations)
-- ============================================================================
-- What it does:
--   Exposes hospital/clinic IDs, names, cities, and states while removing
--   unused street addresses, phone numbers, and raw GPS coordinates.

CREATE OR REPLACE VIEW vw_dim_organizations AS
SELECT 
    Id AS organization_id,
    Name AS organization_name,
    City AS city,
    State AS state
FROM organizations;


-- ============================================================================
-- VIEW 3: DIMENSION - PATIENTS (vw_dim_patients)
-- ============================================================================
-- What it does:
--   Creates a clean patient profile with full name, gender, race, city,
--   state, and birth date—excluding sensitive/unused IDs (SSN, Passport).

CREATE OR REPLACE VIEW vw_dim_patients AS
SELECT 
    Id AS patient_id,
    CONCAT(First, ' ', Last) AS patient_name,
    BirthDate AS birth_date,
    Gender AS gender,
    Race AS race,
    Ethnicity AS ethnicity,
    City AS city,
    State AS state
FROM patients;


-- ============================================================================
-- VIEW 4: FACT - ENCOUNTERS (vw_fact_encounters)
-- ============================================================================
-- What it does:
--   Exposes visit-level billed costs, insurance coverage, and derived patient
--   responsibility, converts ISO text timestamps into clean DATE values, and
--   replaces blank clinical reasons with 'Routine / Unspecified Encounter'.

CREATE OR REPLACE VIEW vw_fact_encounters AS
SELECT 
    Id AS encounter_id,
    DATE(LEFT(Start, 10)) AS encounter_date,
    Patient AS patient_id,
    Organization AS organization_id,
    Payer AS payer_id,
    EncounterClass AS care_setting,
    Description AS encounter_description,
    COALESCE(NULLIF(ReasonDescription, ''), 'Routine / Unspecified Encounter') AS clinical_reason,
    Base_Encounter_Cost AS base_encounter_cost,
    Total_Claim_Cost AS total_billed_cost,
    (Total_Claim_Cost - Base_Encounter_Cost) AS line_item_cost,
    Payer_Coverage AS insurance_paid,
    (Total_Claim_Cost - Payer_Coverage) AS patient_responsibility
FROM encounters;


-- ============================================================================
-- VIEW 5: FACT - PAYMENTS (vw_fact_payments)
-- ============================================================================
-- What it does:
--   Filters claims_transactions strictly to actual PAYMENT events (252,335
--   rows) to track cash collected by payment method (ECHECK, CC, CASH, CHECK,
--   COPAY) without mixing in CHARGE or TRANSFER rows.

CREATE OR REPLACE VIEW vw_fact_payments AS
SELECT 
    Id AS transaction_id,
    ClaimID AS claim_id,
    AppointmentID AS encounter_id,
    PatientID AS patient_id,
    PlaceOfService AS organization_id,
    DATE(LEFT(FromDate, 10)) AS payment_date,
    Method AS payment_method,
    Payments AS payment_amount
FROM claims_transactions
WHERE Type = 'PAYMENT';
