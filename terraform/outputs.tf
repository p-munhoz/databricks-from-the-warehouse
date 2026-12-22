output "current_user" {
  description = "Authenticated Databricks user."
  value       = data.databricks_current_user.me.user_name
}

output "catalog_name" {
  description = "Unity Catalog catalog used for the series."
  value       = var.catalog_name
}

output "schemas" {
  description = "Full names (catalog.schema) of the managed schemas."
  value = {
    for layer, schema in databricks_schema.layers :
    layer => "${schema.catalog_name}.${schema.name}"
  }
}

output "landing_volume_path" {
  description = "Unity Catalog volume path for raw file uploads and Auto Loader / COPY INTO."
  value       = "/Volumes/${databricks_volume.landing.catalog_name}/${databricks_volume.landing.schema_name}/${databricks_volume.landing.name}"
}

output "sql_warehouse_ids" {
  description = "Available SQL Warehouse IDs in the workspace (Starter Serverless Warehouse on Free Edition)."
  value       = data.databricks_sql_warehouses.all.ids
}

output "workspace_directory" {
  description = "Workspace folder managed for this environment."
  value       = databricks_directory.project_env.path
}
