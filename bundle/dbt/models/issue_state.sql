{{ config(materialized='view') }}

SELECT
  repo_id,
  issue_number,
  CASE WHEN action = 'closed' THEN 'closed' ELSE 'open' END AS last_observed_state,
  event_ts AS last_event_ts
FROM {{ ref('silver_issue_events') }}
WHERE action IN ('opened', 'closed', 'reopened')
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY repo_id, issue_number
  ORDER BY event_ts DESC, event_id DESC
) = 1
