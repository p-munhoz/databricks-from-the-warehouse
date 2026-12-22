"""Download 24 hours of GH Archive events filtered to six data engineering repos.

No personal usernames or text bodies are stored; actor logins are reduced to an
`is_bot` boolean flag.
"""
import concurrent.futures
import gzip
import json
import sys
import urllib.request
from collections import Counter
from pathlib import Path

REPOS = {
    "apache/airflow",
    "dagster-io/dagster",
    "dbt-labs/dbt-core",
    "delta-io/delta",
    "duckdb/duckdb",
    "pola-rs/polars",
}


def fetch_hour(date_str: str, hour: int) -> list[dict]:
    url = f"https://data.gharchive.org/{date_str}-{hour}.json.gz"
    req = urllib.request.Request(url, headers={"User-Agent": "databricks-from-the-warehouse/1.0"})
    rows: list[dict] = []
    with urllib.request.urlopen(req, timeout=60) as resp:
        with gzip.GzipFile(fileobj=resp) as gz:
            for raw_line in gz:
                # Fast byte pre-filter before JSON parsing
                if not any(r.encode("utf-8") in raw_line for r in REPOS):
                    continue
                ev = json.loads(raw_line)
                repo_name = ev.get("repo", {}).get("name")
                if repo_name not in REPOS:
                    continue
                payload = ev.get("payload") or {}
                actor_login = (ev.get("actor") or {}).get("login") or ""
                is_bot = actor_login.endswith("[bot]") or actor_login.endswith("-bot")
                issue = payload.get("issue") or payload.get("pull_request") or {}
                pr = payload.get("pull_request") or {}
                rows.append(
                    {
                        "event_id": int(ev["id"]),
                        "event_type": ev["type"],
                        "repo_id": int(ev["repo"]["id"]),
                        "repo_name": repo_name,
                        "is_bot": is_bot,
                        "action": payload.get("action"),
                        "issue_number": issue.get("number"),
                        "pr_merged": pr.get("merged") if "merged" in pr else None,
                        "created_at": ev["created_at"],
                    }
                )
    return rows


def main() -> None:
    date_str = sys.argv[1] if len(sys.argv) > 1 else "2025-11-18"
    out_dir = Path(__file__).parent / "fixtures" / "oss_benchmark"
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / f"gharchive-{date_str}.jsonl.gz"

    all_rows: list[dict] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        futures = {pool.submit(fetch_hour, date_str, h): h for h in range(24)}
        for fut in concurrent.futures.as_completed(futures):
            all_rows.extend(fut.result())

    all_rows.sort(key=lambda r: (r["created_at"], r["event_id"]))
    with gzip.open(out_path, "wt", encoding="utf-8") as fh:
        for row in all_rows:
            fh.write(json.dumps(row) + "\n")

    by_repo = Counter(r["repo_name"] for r in all_rows)
    by_type = Counter(r["event_type"] for r in all_rows)
    bots = sum(1 for r in all_rows if r["is_bot"])
    print(f"Wrote {len(all_rows)} events ({out_path.stat().st_size / 1024:.1f} KB) to {out_path}")
    print(f"Bots: {bots} ({bots / max(len(all_rows), 1) * 100:.1f}%)")
    print("By repo:", dict(by_repo.most_common()))
    print("By type:", dict(by_type.most_common()))


if __name__ == "__main__":
    main()
