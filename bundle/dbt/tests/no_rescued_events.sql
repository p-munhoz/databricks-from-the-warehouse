SELECT _source_file
FROM {{ source('bronze', 'github_events') }}
WHERE _rescued_data IS NOT NULL
