{{
  config(
    materialized='incremental',
    schema='gold',
    incremental_strategy='replace_where',
    incremental_predicates=[replay_window('event_date')]
  )
}}

SELECT
  repo_id,
  event_date,
  COUNT(*) AS events,
  COUNT_IF(action = 'opened') AS openings,
  COUNT_IF(action = 'closed') AS closures,
  COUNT_IF(action = 'reopened') AS reopenings
FROM {{ ref('silver_issue_events') }}
{% if is_incremental() %}
WHERE {{ replay_window('event_date') }}
{% endif %}
GROUP BY repo_id, event_date
