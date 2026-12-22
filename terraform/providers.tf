# Workspace-scoped provider configuration.
# Authenticate locally once with:
#   databricks auth login --host https://<your-workspace> --profile free-edition
provider "databricks" {
  profile = var.databricks_profile
}
