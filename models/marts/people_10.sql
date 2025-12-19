
{{ config(
    schema='CORE',
    materialized='incremental',
    incremental_strategy='merge',
    unique_key=['natural_key'],
    on_schema_change='sync_all_columns'
) }}

WITH src AS (
  SELECT
    -- 10 standardized columns coming from Step 6
    first_name,
    last_name,
    gender,
    dob_yyyymmdd,     -- string in YYYYMMDD per your requirement
    email,
    phone,
    address,
    city,
    state,
    country
  FROM {{ ref('stg_people__standardized') }}
),

-- Build a deterministic natural key:
-- Prefer email; else phone; else a hash of name+dob+city to avoid duplicates.
keys AS (
  SELECT
    *,
    COALESCE(
      email,
      phone,
      MD5(CONCAT_WS('|',
        COALESCE(first_name,''),
        COALESCE(last_name,''),
        COALESCE(dob_yyyymmdd,''),
        COALESCE(city,'')
      ))
    ) AS natural_key
  FROM src
)

SELECT
  natural_key,
  first_name,
  last_name,
  gender,
  dob_yyyymmdd,
  email,
  phone,
  address,
  city,
  state,
  country
FROM keys

{% if is_incremental() %}
-- Only insert new/changed rows since last run (using natural_key for merge)
WHERE natural_key NOT IN (
  SELECT natural_key FROM {{ this }}
)
