data "databricks_current_user" "me" {}

# Databricks Free Edition includes a single pre-provisioned 2X-Small Serverless SQL Warehouse.
# Custom warehouses and resizing are not available, so Terraform reads it as a data source.
data "databricks_sql_warehouses" "all" {}
