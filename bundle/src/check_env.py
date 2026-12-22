# Databricks notebook source
dbutils.widgets.text("catalog", "workspace")
dbutils.widgets.text("schema_prefix", "dev_dfw")
dbutils.widgets.text("target", "dev")

catalog = dbutils.widgets.get("catalog")
schema_prefix = dbutils.widgets.get("schema_prefix")
target = dbutils.widgets.get("target")

print(f"Target: {target}")
print(f"Catalog: {catalog}")
print(f"Schema prefix: {schema_prefix}")

schemas = spark.sql(f"SHOW SCHEMAS IN {catalog} LIKE '{schema_prefix}_*'").collect()
print("Managed schemas:", [row.databaseName for row in schemas])
