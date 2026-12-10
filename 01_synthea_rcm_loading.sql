/*
================================================================================
PROJECT: Healthcare Revenue Cycle & Financial Performance Analysis (Synthea)
SCRIPT:  01_synthea_rcm_loading.sql
AUTHOR:  Muhammad Usama
PURPOSE: Create the database, define the 7 core financial and clinical tables,
         and bulk-load raw CSV files into MySQL.
================================================================================
*/


-- ============================================================================
-- STEP 1: DATABASE SETUP & BULK IMPORT CONFIGURATION
-- ============================================================================
-- What we did:
--   Created a dedicated database (synthea_rcm) and enabled local_infile.
-- Why:
--   claims_transactions.csv is ~303 MB (over 1 million line-item rows).
--   Using MySQL Workbench's point-and-click import wizard freezes on files
--   this large, whereas LOAD DATA LOCAL INFILE loads it in a few seconds.

CREATE DATABASE IF NOT EXISTS synthea_rcm;
USE synthea_rcm;

SET GLOBAL local_infile = 1;


-- ============================================================================
-- STEP 2: CREATE THE 3 REFERENCE TABLES (PAYERS, ORGANIZATIONS, PROVIDERS)
-- ============================================================================
-- What we did:
--   Created the lookup tables for insurance companies, hospitals/clinics,
--   and doctors, using DECIMAL(15,2) for all dollar columns.
-- Why:
--   DECIMAL(15,2) stores exact base-10 currency values without binary rounding
--   errors.
-- Hurdle & Fix:
--   The latest online Synthea documentation lists an 'Ownership' column in
--   payers.csv and 'Encounters'/'Procedures' columns in providers.csv. When
--   we first loaded our 2021 CSV files against that newer schema, columns
--   shifted left by one position (putting street addresses into Ownership).
--   We inspected the actual CSV headers via PowerShell, dropped the shifted
--   tables, and recreated them to match our exact 2021 CSV headers.

DROP TABLE IF EXISTS payers;
CREATE TABLE payers (
    Id VARCHAR(50) PRIMARY KEY,
    Name VARCHAR(150),
    Address VARCHAR(150),
    City VARCHAR(100),
    State_Headquartered VARCHAR(20),
    Zip VARCHAR(20),
    Phone VARCHAR(50),
    Amount_Covered DECIMAL(15,2),
    Amount_Uncovered DECIMAL(15,2),
    Revenue DECIMAL(15,2),
    Covered_Encounters INT,
    Uncovered_Encounters INT,
    Covered_Medications INT,
    Uncovered_Medications INT,
    Covered_Procedures INT,
    Uncovered_Procedures INT,
    Covered_Immunizations INT,
    Uncovered_Immunizations INT,
    Unique_Customers INT,
    QOLS_Avg DECIMAL(10,4),
    Member_Months INT
);

DROP TABLE IF EXISTS organizations;
CREATE TABLE organizations (
    Id VARCHAR(50) PRIMARY KEY,
    Name VARCHAR(150),
    Address VARCHAR(150),
    City VARCHAR(100),
    State VARCHAR(20),
    Zip VARCHAR(20),
    Lat DECIMAL(10,6),
    Lon DECIMAL(10,6),
    Phone VARCHAR(50),
    Revenue DECIMAL(15,2),
    Utilization INT
);

DROP TABLE IF EXISTS providers;
CREATE TABLE providers (
    Id VARCHAR(50) PRIMARY KEY,
    Organization VARCHAR(50),
    Name VARCHAR(150),
    Gender VARCHAR(10),
    Speciality VARCHAR(150),
    Address VARCHAR(150),
    City VARCHAR(100),
    State VARCHAR(20),
    Zip VARCHAR(20),
    Lat DECIMAL(10,6),
    Lon DECIMAL(10,6),
    Utilization INT
);


-- ============================================================================
-- STEP 3: CREATE THE 4 CORE PATIENT & FINANCIAL TABLES
-- ============================================================================
-- What we did:
--   Created tables for patients, encounters (visits), claims (summary bills),
--   and claims_transactions (line-item charges, payments, adjustments, transfers).
-- Why:
--   Separating summary tables (1 row per visit/claim) from the transaction
--   ledger (multiple rows per claim) preserves the true data grain and prevents
--   double-counting during joins.
-- Hurdle & Fix:
--   Removed the 'Income' column from patients.csv because our 2021 dataset
--   version ends at 'Healthcare_Coverage'.

DROP TABLE IF EXISTS patients;
CREATE TABLE patients (
    Id VARCHAR(50) PRIMARY KEY,
    BirthDate DATE,
    DeathDate VARCHAR(20),
    SSN VARCHAR(30),
    Drivers VARCHAR(30),
    Passport VARCHAR(30),
    Prefix VARCHAR(20),
    First VARCHAR(100),
    Middle VARCHAR(100),
    Last VARCHAR(100),
    Suffix VARCHAR(20),
    Maiden VARCHAR(100),
    Marital VARCHAR(10),
    Race VARCHAR(50),
    Ethnicity VARCHAR(50),
    Gender VARCHAR(10),
    BirthPlace VARCHAR(150),
    Address VARCHAR(150),
    City VARCHAR(100),
    State VARCHAR(50),
    County VARCHAR(100),
    Zip VARCHAR(20),
    Lat DECIMAL(10,6),
    Lon DECIMAL(10,6),
    Healthcare_Expenses DECIMAL(15,2),
    Healthcare_Coverage DECIMAL(15,2)
);

DROP TABLE IF EXISTS encounters;
CREATE TABLE encounters (
    Id VARCHAR(50) PRIMARY KEY,
    Start VARCHAR(30),
    Stop VARCHAR(30),
    Patient VARCHAR(50),
    Organization VARCHAR(50),
    Provider VARCHAR(50),
    Payer VARCHAR(50),
    EncounterClass VARCHAR(50),
    Code VARCHAR(50),
    Description VARCHAR(255),
    Base_Encounter_Cost DECIMAL(15,2),
    Total_Claim_Cost DECIMAL(15,2),
    Payer_Coverage DECIMAL(15,2),
    ReasonCode VARCHAR(50),
    ReasonDescription VARCHAR(255)
);

DROP TABLE IF EXISTS claims;
CREATE TABLE claims (
    Id VARCHAR(50) PRIMARY KEY,
    PatientID VARCHAR(50),
    ProviderID VARCHAR(50),
    PrimaryPatientInsuranceID VARCHAR(50),
    SecondaryPatientInsuranceID VARCHAR(50),
    DepartmentID INT,
    PatientDepartmentID INT,
    Diagnosis1 VARCHAR(50),
    Diagnosis2 VARCHAR(50),
    Diagnosis3 VARCHAR(50),
    Diagnosis4 VARCHAR(50),
    Diagnosis5 VARCHAR(50),
    Diagnosis6 VARCHAR(50),
    Diagnosis7 VARCHAR(50),
    Diagnosis8 VARCHAR(50),
    ReferringProviderID VARCHAR(50),
    AppointmentID VARCHAR(50),
    CurrentIllnessDate VARCHAR(30),
    ServiceDate VARCHAR(30),
    SupervisingProviderID VARCHAR(50),
    Status1 VARCHAR(20),
    Status2 VARCHAR(20),
    StatusP VARCHAR(20),
    Outstanding1 DECIMAL(15,2),
    Outstanding2 DECIMAL(15,2),
    OutstandingP DECIMAL(15,2),
    LastBilledDate1 VARCHAR(30),
    LastBilledDate2 VARCHAR(30),
    LastBilledDateP VARCHAR(30),
    HealthcareClaimTypeID1 INT,
    HealthcareClaimTypeID2 INT
);

DROP TABLE IF EXISTS claims_transactions;
CREATE TABLE claims_transactions (
    Id VARCHAR(50) PRIMARY KEY,
    ClaimID VARCHAR(50),
    ChargeID INT,
    PatientID VARCHAR(50),
    Type VARCHAR(30),
    Amount DECIMAL(15,2),
    Method VARCHAR(30),
    FromDate VARCHAR(30),
    ToDate VARCHAR(30),
    PlaceOfService VARCHAR(50),
    ProcedureCode VARCHAR(50),
    Modifier1 VARCHAR(20),
    Modifier2 VARCHAR(20),
    DiagnosisRef1 INT,
    DiagnosisRef2 INT,
    DiagnosisRef3 INT,
    DiagnosisRef4 INT,
    Units INT,
    DepartmentID INT,
    Notes VARCHAR(255),
    UnitAmount DECIMAL(15,2),
    TransferOutID INT,
    TransferType VARCHAR(10),
    Payments DECIMAL(15,2),
    Adjustments DECIMAL(15,2),
    Transfers DECIMAL(15,2),
    Outstanding DECIMAL(15,2),
    AppointmentID VARCHAR(50),
    LineNote VARCHAR(255),
    PatientInsuranceID VARCHAR(50),
    FeeScheduleID INT,
    ProviderID VARCHAR(50),
    SupervisingProviderID VARCHAR(50)
);


-- ============================================================================
-- STEP 4: BULK-LOAD ALL 7 CSV FILES
-- ============================================================================
-- What we did:
--   Loaded all 7 CSV files into MySQL, skipping row 1 (column headers).
-- Results & Notes on Warnings:
--   All rows loaded cleanly with zero failed records:
--     - payers: 10 rows
--     - organizations: 1,127 rows
--     - providers: 5,056 rows
--     - patients, encounters, claims, claims_transactions: fully loaded
--   MySQL showed harmless informational notices (Warning 1265) because GPS
--   coordinates (Lat/Lon) were rounded from 14 decimal places to 6 decimal
--   places, and blank optional numeric fields (e.g., DiagnosisRef2,
--   TransferOutID) were converted from empty strings ("") to 0.

LOAD DATA LOCAL INFILE 'C:/Users/usama/OneDrive - DIMENSION DATA/Documents/RCM Analytics Synthea/csv/payers.csv'
INTO TABLE payers FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/Users/usama/OneDrive - DIMENSION DATA/Documents/RCM Analytics Synthea/csv/organizations.csv'
INTO TABLE organizations FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/Users/usama/OneDrive - DIMENSION DATA/Documents/RCM Analytics Synthea/csv/providers.csv'
INTO TABLE providers FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/Users/usama/OneDrive - DIMENSION DATA/Documents/RCM Analytics Synthea/csv/patients.csv'
INTO TABLE patients FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/Users/usama/OneDrive - DIMENSION DATA/Documents/RCM Analytics Synthea/csv/encounters.csv'
INTO TABLE encounters FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/Users/usama/OneDrive - DIMENSION DATA/Documents/RCM Analytics Synthea/csv/claims.csv'
INTO TABLE claims FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/Users/usama/OneDrive - DIMENSION DATA/Documents/RCM Analytics Synthea/csv/claims_transactions.csv'
INTO TABLE claims_transactions FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;
