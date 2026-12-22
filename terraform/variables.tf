variable "databricks_profile" {
  description = "Profile name in ~/.databrickscfg created via `databricks auth login`."
  type        = string
  default     = "free-edition"
}

variable "catalog_name" {
  description = "Unity Catalog catalog name. Databricks Free Edition provides the managed `workspace` catalog by default."
  type        = string
  default     = "workspace"
}

variable "environment" {
  description = "Target environment (`dev` or `prod`). On Free Edition (single workspace), environments are isolated by schema prefix."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be either \"dev\" or \"prod\"."
  }
}

variable "project_prefix" {
  description = "Short prefix for all schemas and workspace folders created by this series."
  type        = string
  default     = "dfw"
}
