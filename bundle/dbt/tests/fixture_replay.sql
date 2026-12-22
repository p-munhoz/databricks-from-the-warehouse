-- The first delivery has two events. The late closure brings the total to three.
WITH delivered AS (
  SELECT COUNT(DISTINCT event_id) AS n
  FROM {{ source('bronze', 'github_events') }}
  WHERE event_id IN (38907781459, 38907827034, 38908048461)
)
SELECT n, last_observed_state, openings, reopenings, closures
FROM delivered
LEFT JOIN {{ ref('issue_state') }} s
  ON s.repo_id = 533754536 AND s.issue_number = 16
LEFT JOIN {{ ref('gold_issue_activity') }} g
  ON g.repo_id = 533754536 AND g.event_date = DATE '2024-06-01'
WHERE n < 2
   OR last_observed_state IS DISTINCT FROM 'open'
   OR openings IS DISTINCT FROM 1
   OR reopenings IS DISTINCT FROM 1
   OR closures IS DISTINCT FROM (n - 2)
