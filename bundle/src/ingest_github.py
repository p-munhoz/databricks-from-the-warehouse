# Databricks notebook source
dbutils.widgets.text("schema_prefix", "dev_dfw")
prefix = dbutils.widgets.get("schema_prefix")
volume = f"/Volumes/workspace/{prefix}_raw/landing"

events = (
    spark.readStream.format("cloudFiles")
    .option("cloudFiles.format", "json")
    .option("cloudFiles.schemaLocation", f"{volume}/_schemas/github")
    .option("cloudFiles.schemaHints", "event_id BIGINT, repo_id BIGINT, issue_number BIGINT, action STRING, created_at STRING")
    .option("cloudFiles.schemaEvolutionMode", "addNewColumns")
    .load(f"{volume}/github/")
    .selectExpr("*", "_metadata.file_path AS _source_file", "current_timestamp() AS _ingested_at")
)

query = (
    events.writeStream.format("delta")
    .outputMode("append")
    .option("checkpointLocation", f"{volume}/_checkpoints/github")
    .option("mergeSchema", "true")
    .trigger(availableNow=True)
    .toTable(f"workspace.{prefix}_bronze.github_events")
)
query.awaitTermination()
