{{
  config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='event_id',
    on_schema_change='fail'
  )
}}

WITH parsed AS (
  SELECT
    event_id,
    repo_id,
    issue_number,
    action,
    CAST(created_at AS TIMESTAMP) AS event_ts,
    CAST(substr(created_at, 1, 10) AS DATE) AS event_date,
    _ingested_at,
    _source_file
  FROM {{ source('bronze', 'github_events') }}
  WHERE _rescued_data IS NULL
)

SELECT event_id, repo_id, issue_number, action, event_ts, event_date
FROM parsed
{% if is_incremental() %}
WHERE {{ replay_window('event_date') }}
{% endif %}
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY event_id
  ORDER BY _ingested_at DESC, _source_file DESC
) = 1
