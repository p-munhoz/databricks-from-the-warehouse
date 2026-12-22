"""Project three public issue events from a local GH Archive gzip file."""
import gzip
import json
import sys
from pathlib import Path

events = {}
with gzip.open(sys.argv[1], "rt", encoding="utf-8") as archive:
    for line in archive:
        if "IssuesEvent" not in line:
            continue
        event = json.loads(line)
        if event["type"] != "IssuesEvent" or event["repo"]["id"] != 533754536:
            continue
        payload = event["payload"]
        if payload["issue"]["number"] != 16:
            continue
        events[event["id"]] = {
            "event_id": int(event["id"]),
            "repo_id": event["repo"]["id"],
            "issue_number": payload["issue"]["number"],
            "action": payload["action"],
            "created_at": event["created_at"],
        }
        if payload["action"] == "closed":
            events[event["id"]]["issue_id"] = payload["issue"]["id"]

# Deliberately deliver the close late and add a column to the second batch.
out = Path(__file__).parent / "fixtures"
out.mkdir(exist_ok=True)
for filename, ids in [
    ("01-initial.jsonl", ["38907781459", "38908048461"]),
    ("02-late.jsonl", ["38907827034"]),
]:
    (out / filename).write_text(
        "".join(json.dumps(events[key]) + "\n" for key in ids), encoding="utf-8"
    )
