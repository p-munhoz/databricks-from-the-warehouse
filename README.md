# Databricks from the Warehouse

Companion repository for the blog series **"Databricks from the Warehouse"** on [blog.pmunhoz.com](https://blog.pmunhoz.com).

## GitHub Analytics

The input contains three real [IssuesEvent records](https://docs.github.com/en/rest/using-the-rest-api/github-event-types#issuesevent) from [GH Archive](https://www.gharchive.org/) on June 1, 2024. The example deliberately delivers the closure after the reopening. Count the closure without changing the last observed state of issue 16 in repository 533754536.

This lab targets **Databricks Free Edition** (non-commercial use only). Use a personal dev environment and the default workspace catalog. The two tiny files under `fixtures/` are ready to upload. No GitHub token or outbound request from a notebook is required. The dev job was verified on Databricks Free Edition on December 22, 2026. The four-run exercise below covers schema evolution, a late file, a backfill and a duplicate delivery.

For the [Part 6 failure and recovery exercise](https://blog.pmunhoz.com/blog/databricks/orchestrating-with-lakeflow-jobs/), authenticate in step 1 and go straight to [step 4](#4-reproduce-the-part-6-failure-on-replay). The other two steps provision and deploy the regular `dev` environment for Part 7. Only the Terraform path requires Terraform.

## Architecture: Terraform vs Databricks Asset Bundles

This repository splits infrastructure and workloads the same way production Databricks teams do:

- `terraform/`: platform infrastructure managed once per environment (Unity Catalog schemas, managed volumes, workspace folders, and data lookups for existing workspace resources).
- `bundle/`: application workloads deployed as code via **Databricks Asset Bundles (DABs)** (Lakeflow Jobs, notebooks, and pipelines covered in Article 7).

## Databricks Free Edition Constraints

Databricks Free Edition differs from paid workspaces in a few important ways that directly shape this setup:

- **Single workspace and single metastore**: no Account Console and no account-level Terraform provider. Environments (`dev` and `prod`) are isolated by schema prefix (`dev_dfw_*`, `prod_dfw_*`) inside the default `workspace` catalog instead of separate workspaces.
- **Single Serverless SQL Warehouse**: Free Edition includes one pre-provisioned `2X-Small` Serverless Starter Warehouse. You cannot create additional warehouses or resize compute, so Terraform reads it as a `data` source rather than managing it as a resource.
- **Serverless compute only**: custom classic clusters are not available. Jobs in `bundle/` run on serverless compute without a cluster block.
- **User-based authentication**: no Service Principal OAuth M2M. Authentication uses OAuth U2M via the Databricks CLI (`databricks auth login`).

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) `>= 1.10`
- [Databricks CLI](https://docs.databricks.com/dev-tools/cli/install.html) `>= 0.240` (or `1.x`)
- A Databricks Free Edition account

## 1. Authenticate once

Set `DATABRICKS_HOST` to the full workspace URL including `https://` for the CLI.

```bash
databricks auth login --host "$DATABRICKS_HOST" --profile free-edition
databricks auth profiles
```

## 2. Provision Platform Resources with Terraform

State is local. For a fresh workspace, run the following commands from the project root. If you already created the schemas and volume in SQL, import them **before** applying as shown in [Part 7](https://blog.pmunhoz.com/blog/databricks/deploying-like-software-terraform-bundles/). If the resources are already managed by another Terraform directory, keep using that state and skip this step.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

To inspect the outputs used by dbt and Asset Bundles:

```bash
terraform output
```

To preview a separate `prod` schema set, switch back to the original state afterwards. This optional example assumes your dev workspace is named `default`.

```bash
terraform workspace new prod
terraform plan -var="environment=prod"
terraform workspace select default
```

## 3. Validate and Deploy the Asset Bundle

Start in the project root again. If your warehouse name differs from `Serverless Starter Warehouse`, export `BUNDLE_VAR_warehouse_id` with the warehouse ID first.

```bash
cd bundle
databricks bundle validate -t dev
databricks bundle deploy -t dev
databricks bundle run smoke_check -t dev
```

## 4. Reproduce the Part 6 failure on replay

Keep `dev` intact, even if you've already loaded both files there. This lab uses a separate `replay` target, its own volume and a new set of schemas. Use SQL Editor for the SQL blocks and run the CLI commands from `bundle/` in this copy of the project. If your warehouse name differs from `Serverless Starter Warehouse`, export `BUNDLE_VAR_warehouse_id` with its ID first.

In SQL Editor, create these objects once. If they already exist, check what owns them before continuing. For a second attempt in your own disposable lab, use the reset below.

```sql
CREATE SCHEMA workspace.dev_dfw_replay_raw;
CREATE SCHEMA workspace.dev_dfw_replay_bronze;
CREATE SCHEMA workspace.dev_dfw_replay_silver;
CREATE SCHEMA workspace.dev_dfw_replay_gold;
CREATE VOLUME workspace.dev_dfw_replay_raw.landing;
```

In your local clone, add this entry under the existing `targets:` key in `bundle/databricks.yml`, aligned with `dev` and `prod`.

```yaml
  replay:
    mode: development
    workspace:
      profile: free-edition
    variables:
      schema_prefix: dev_dfw_replay
```

Check the workspace and target in the validation summary before deploying.

```bash
databricks bundle validate -t replay
databricks bundle deploy -t replay
```

### Deliver the files one at a time

Copy only the first file, wait for the run to finish and check the first row of the [results table](#what-the-four-runs-showed) before continuing.

```bash
landing=dbfs:/Volumes/workspace/dev_dfw_replay_raw/landing/github
databricks fs mkdir "$landing" -p free-edition
databricks fs cp ../fixtures/01-initial.jsonl "$landing/01-initial.jsonl" -p free-edition
databricks bundle run github_analytics -t replay
```

Now deliver the closure and move the end of the window forward by a week.

```bash
databricks fs cp ../fixtures/02-late.jsonl "$landing/02-late.jsonl" -p free-edition
databricks bundle run github_analytics -t replay --params run_date=2024-06-08
```

The new column can trigger a notebook retry. Once ingestion succeeds, Bronze holds three events, but the June 8 window starts on June 2. Silver and Gold both miss the June 1 closure, so expect a failed run with `FAIL 1 fixture_replay`. If the notebook itself never succeeds, inspect its error before continuing.

Backfill the day without uploading either file again.

```bash
databricks bundle run github_analytics -t replay --params run_date=2024-06-01
```

The checkpoint prevents another read of the files. dbt rereads the affected day from Bronze, and the closure count increases from zero to one while the issue stays open.

### What the four runs showed

| Delivery | `run_date` | Bronze | Silver | Gold events | Closures | Last state |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| First file | June 1 | 2 | 2 | 2 | 0 | open |
| Late closure | June 8 | 3 | 2 | 2 | 0 | open |
| Backfill, no new file | June 1 | 3 | 3 | 3 | 1 | open |
| Same closure under a new name | June 1 | 4 | 3 | 3 | 1 | open |

For the last row, copy the late file under a new name and run the job again from `bundle/`.

```bash
databricks fs cp ../fixtures/02-late.jsonl "$landing/03-retry.jsonl" -p free-edition
databricks bundle run github_analytics -t replay --params run_date=2024-06-01
```

If you want to check each stage yourself, run this query after every delivery. It is scoped to the sample issue and assumes the two input files are the only source for these tables.

```sql
SELECT
  (SELECT COUNT(*) FROM workspace.dev_dfw_replay_bronze.github_events) AS bronze,
  (SELECT COUNT(*) FROM workspace.dev_dfw_replay_silver.silver_issue_events) AS silver,
  g.events, g.closures, s.last_observed_state
FROM workspace.dev_dfw_replay_gold.gold_issue_activity g
JOIN workspace.dev_dfw_replay_silver.issue_state s USING (repo_id)
WHERE repo_id = 533754536 AND issue_number = 16
  AND event_date = DATE '2024-06-01';
```

### Reset the disposable replay

Skip this step if you want to keep the results. To reproduce the first delivery again, wait until the replay job has stopped and verify that the following objects contain only your sample data. In SQL Editor, remove the replay view and its tables.

```sql
DROP VIEW IF EXISTS workspace.dev_dfw_replay_silver.issue_state;
DROP TABLE IF EXISTS workspace.dev_dfw_replay_gold.gold_issue_activity;
DROP TABLE IF EXISTS workspace.dev_dfw_replay_silver.silver_issue_events;
DROP TABLE IF EXISTS workspace.dev_dfw_replay_bronze.github_events;
```

Remove the delivered files, inferred schema and checkpoint together. Leaving the checkpoint in place can make Auto Loader skip the first file, while keeping the schema means it already knows about `issue_id`.

```bash
root=dbfs:/Volumes/workspace/dev_dfw_replay_raw/landing
databricks fs rm -r "$root/github" -p free-edition
databricks fs rm -r "$root/_schemas/github" -p free-edition
databricks fs rm -r "$root/_checkpoints/github" -p free-edition
```

The empty volume, schemas and deployed job are ready for [the first delivery](#deliver-the-files-one-at-a-time).

## Local dbt alternative

The supplied profiles use the regular `dev` and `prod` schemas. The `replay` job generates its own dbt profile. For local builds after ingestion in `dev`, install `dbt-databricks==1.12.2` in a virtual environment. Merge `profiles.yml.example` into `~/.dbt/profiles.yml`. Set `DATABRICKS_HOST` to the hostname without the URL scheme for dbt and `DATABRICKS_WAREHOUSE_ID` to your SQL warehouse ID. Use the CLI profile with the full workspace URL for the bundle. From `bundle/dbt/`, run `dbt debug` and `dbt build --target dev --vars '{"run_date":"2024-06-01"}'`. Both targets assume the supplied schema names ending in `_silver`.

## Recreate the input (optional)

From the project root, download the original hour locally and regenerate the projected records. Only IDs, actions and timestamps go into the files. The split and the extra field on the late file are intentional.

```bash
curl -fsSL https://data.gharchive.org/2024-06-01-12.json.gz -o /tmp/gh-2024-06-01-12.json.gz
python3 extract.py /tmp/gh-2024-06-01-12.json.gz
```

## 5. 24-hour OSS Data Engineering dataset and AI/BI Dashboard (Part 14)

Alongside the three-event regression fixture, `fixtures/oss_benchmark/gharchive-2025-11-18.jsonl.gz` (5.9 KB) holds 426 real public GitHub events from November 18, 2025 (UTC) across six data engineering repositories (`apache/airflow`, `duckdb/duckdb`, `dbt-labs/dbt-core`, `delta-io/delta`, `dagster-io/dagster`, and `pola-rs/polars`). Actor logins are reduced to an `is_bot` boolean flag so no personal usernames are stored.

To regenerate the snapshot for another UTC date:

```bash
python3 extract_oss.py 2025-11-18
```

Upload the archive to your landing Volume, load it with `read_files(...)` into `workspace.dev_dfw_dashboard.oss_events` (see Part 14), and import or inspect the two-page Lakeview dashboard definition stored in `bundle/dashboards/github_activity.lvdash.json`.
