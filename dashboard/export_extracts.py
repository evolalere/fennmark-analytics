"""Export the dashboard extracts from BigQuery to CSV.

Tableau Public cannot connect to BigQuery, so the dashboard reads CSV files. This script
writes one file per rpt_ model (models/marts/reporting) into dashboard/extracts/, plus a
manifest with the row count and a hash of each file.

    python dashboard/export_extracts.py                      # from the repo root
    python dashboard/export_extracts.py --dataset dbt_ci_marts

The script holds no logic: every figure is computed and tested in dbt. Rows are sorted and
nothing time-dependent is written, so a second run on unchanged data leaves `git status` clean.
"""

import argparse
import csv
import datetime
import decimal
import hashlib
import json
import sys
from pathlib import Path

PROJECT = "fennmark-analytics"
DEFAULT_DATASET = "dbt_dev_marts"
OUT_DIR = Path(__file__).parent / "extracts"

# model name -> the columns that identify a row, used to sort the file
EXTRACTS = {
    "rpt_funnel_by_device": ["device_category", "step_number"],
    "rpt_orders_weekly_by_channel": ["order_week", "channel"],
    "rpt_cohorts": ["cohort_type", "cohort_week", "weeks_since_first"],
    "rpt_reconciliation": ["source_system", "reconciliation_detail"],
}


def to_text(value):
    """One fixed text form per type, so the same data always gives the same file."""
    if value is None:
        return ""
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, decimal.Decimal):
        return format(value.normalize(), "f")
    if isinstance(value, (datetime.date, datetime.datetime)):
        return value.isoformat()
    return str(value)


def export_table(client, dataset, table, sort_columns):
    sql = (
        f"select * from `{PROJECT}.{dataset}.{table}` "
        f"order by {', '.join(sort_columns)}"
    )
    result = client.query(sql).result()
    header = [field.name for field in result.schema]
    rows = [[to_text(value) for value in row.values()] for row in result]
    if not rows:
        sys.exit(f"{table}: no rows returned. Has `dbt build --select marts.reporting` run?")

    path = OUT_DIR / f"{table}.csv"
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(rows)

    return {
        "rows": len(rows),
        "columns": header,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dataset", default=DEFAULT_DATASET, help="dataset holding the rpt_ models")
    args = parser.parse_args()

    from google.cloud import bigquery  # imported here so that --help works without it

    client = bigquery.Client(project=PROJECT)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    manifest = {}
    for table, sort_columns in EXTRACTS.items():
        manifest[table] = export_table(client, args.dataset, table, sort_columns)
        print(f"{table:<32} {manifest[table]['rows']:>5} rows  {manifest[table]['sha256'][:12]}")

    manifest_path = OUT_DIR / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(manifest)} extracts and manifest.json to {OUT_DIR}")


if __name__ == "__main__":
    main()
