WITH expected AS (
  SELECT repo_id, event_date, COUNT(*) AS events
  FROM {{ ref('silver_issue_events') }}
  GROUP BY repo_id, event_date
)
SELECT *
FROM expected e FULL OUTER JOIN {{ ref('gold_issue_activity') }} g
  USING (repo_id, event_date)
WHERE e.events IS DISTINCT FROM g.events
   OR g.events <> g.openings + g.closures + g.reopenings
