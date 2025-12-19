
{{ config(materialized='table') }}

WITH src AS (
  SELECT
    row_obj
  FROM PEOPLE_DB.RAW.VW_RAW_PEOPLE_ROWS
),

calc AS (
  SELECT
    /* ---- raw values from synonyms ---- */
    /* Names */
    COALESCE(
      row_obj:"first name"::string,
      row_obj:"first_name"::string,
      row_obj:"FirstName"::string
    ) AS first_name_raw,

    COALESCE(
      row_obj:"last-name"::string,
      row_obj:"last_name"::string,
      row_obj:"LastName"::string
    ) AS last_name_raw,

    COALESCE(
      row_obj:"Name"::string,
      row_obj:"name"::string
    ) AS name_raw,

    /* Gender */
    COALESCE(
      row_obj:"Gender"::string,
      row_obj:"gender"::string,
      row_obj:"SEX"::string,
      row_obj:"Sex"::string
    ) AS gender_raw,

    /* DOB raw */
    COALESCE(
      row_obj:"DOB"::string,
      row_obj:"dob"::string,
      row_obj:"DateOfBirth"::string,
      row_obj:"dateofbirth"::string
    ) AS dob_raw,

    /* Email / Phone / Address / City / State / Country */
    COALESCE(row_obj:"email"::string, row_obj:"email_address"::string, row_obj:"Email"::string) AS email_raw,
    COALESCE(row_obj:"Phone_Number"::string, row_obj:"mobile"::string, row_obj:"contact"::string, row_obj:"phone"::string) AS phone_raw,
    COALESCE(row_obj:"Address"::string, row_obj:"addr"::string, row_obj:"street_address"::string) AS address_raw,
    COALESCE(row_obj:"City"::string, row_obj:"city"::string, row_obj:"town"::string) AS city_raw,
    COALESCE(row_obj:"State"::string, row_obj:"state"::string, row_obj:"province"::string) AS state_raw,
    COALESCE(row_obj:"Country"::string, row_obj:"country"::string, row_obj:"nation"::string) AS country_raw,

    /* ---- cleaned single-name string (for fallback splitting) ---- */
    /* Replace commas with spaces, collapse multiple spaces to single space */
    REGEXP_REPLACE(REGEXP_REPLACE(COALESCE(name_raw, ''), ',', ' '), ' +', ' ') AS name_clean,

    /* ---- derived: first_name ---- */
    CASE
      WHEN first_name_raw IS NOT NULL THEN first_name_raw
      WHEN name_clean <> ''            THEN SPLIT_PART(name_clean, ' ', 1)
      ELSE NULL
    END AS first_name,

    /* ---- derived: last_name ---- */
    CASE
      WHEN last_name_raw IS NOT NULL THEN last_name_raw
      WHEN name_clean <> ''          THEN NULLIF(REGEXP_REPLACE(name_clean, '^[^ ]+ ', ''), '')
      ELSE NULL
    END AS last_name,

    /* ---- derived: gender ---- */
    CASE LOWER(gender_raw)
      WHEN 'm'      THEN 'Male'
      WHEN 'male'   THEN 'Male'
      WHEN 'man'    THEN 'Male'
      WHEN 'f'      THEN 'Female'
      WHEN 'female' THEN 'Female'
      WHEN 'woman'  THEN 'Female'
      WHEN 'o'      THEN 'Other'
      WHEN 'u'      THEN 'Unknown'
      WHEN 'unknown'           THEN 'Unknown'
      WHEN 'prefer_not_to_say' THEN 'Unknown'
      ELSE NULL
    END AS gender,

    /* ---- split DOB parsing into separate columns (avoid nested function chains) ---- */
    TRY_TO_DATE(dob_raw, 'YYYY-MM-DD')   AS dob_ymd_dash,
    TRY_TO_DATE(dob_raw, 'YYYY/MM/DD')   AS dob_ymd_slash,
    TRY_TO_DATE(dob_raw, 'DD/MM/YYYY')   AS dob_dmy_slash,
    TRY_TO_DATE(dob_raw, 'DD-MM-YYYY')   AS dob_dmy_dash,
    TRY_TO_DATE(dob_raw, 'MM-DD-YYYY')   AS dob_mdy_dash,
    TRY_TO_DATE(dob_raw, 'DD-MON-YYYY')  AS dob_dmon_dash,
    TRY_TO_DATE(dob_raw, 'YYYYMMDD')     AS dob_basic
  FROM src
)

SELECT
  /* Final 10 columns */
  first_name,
  last_name,
  gender,
  TO_CHAR(
    COALESCE(
      dob_ymd_dash,
      dob_ymd_slash,
      dob_dmy_slash,
      dob_dmy_dash,
      dob_mdy_dash,
      dob_dmon_dash,
      dob_basic
    ),
    'YYYYMMDD'
  ) AS dob_yyyymmdd,
  email_raw   AS email,
  phone_raw   AS phone,
  address_raw AS address,
  city_raw    AS city,
  state_raw   AS state,
  country_raw AS country
FROM calc
