locals {
  schema_prefix = "${var.environment}_${var.project_prefix}"

  layers = {
    raw    = "Raw landing zone for external files and volumes (Article 4)."
    bronze = "Ingested raw Delta tables with minimal transformation (Articles 2, 4)."
    silver = "Cleaned and conformed tables built with dbt (Article 5)."
    gold   = "Analytics-ready marts and aggregates (Articles 5, 8)."
  }
}

resource "databricks_schema" "layers" {
  for_each = local.layers

  catalog_name  = var.catalog_name
  name          = "${local.schema_prefix}_${each.key}"
  comment       = "${each.value} Managed by Terraform (${var.environment})."
  force_destroy = var.environment == "dev"
}

resource "databricks_volume" "landing" {
  name         = "landing"
  catalog_name = var.catalog_name
  schema_name  = databricks_schema.layers["raw"].name
  volume_type  = "MANAGED"
  comment      = "Managed Unity Catalog volume for raw public dataset files (${var.environment})."
}
