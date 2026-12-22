resource "databricks_directory" "project_env" {
  path = "/Users/${data.databricks_current_user.me.user_name}/${var.project_prefix}/${var.environment}"
}
