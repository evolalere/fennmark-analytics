# Dashboard

The Fennmark dashboard is published on [Tableau Public](https://public.tableau.com/app/profile/eniolaolalere/vizzes).

Tableau Public cannot connect to BigQuery, so the dashboard reads the four CSV files in
`extracts/`. Each file is one `rpt_` model from `models/marts/reporting/`, exported as it is.
The figures are computed and tested in dbt; the workbook only divides one sum by another.

| File | One row per | Feeds |
| --- | --- | --- |
| `rpt_funnel_by_device.csv` | device category x funnel step | View-to-purchase funnel |
| `rpt_orders_weekly_by_channel.csv` | order week x channel | Headline figures, orders per week, cancellation and return rate |
| `rpt_cohorts.csv` | cohort type x cohort week x weeks since first | The two cohort heatmaps |
| `rpt_reconciliation.csv` | source system x reconciliation detail | GA4 against backend |

## Regenerate the extracts

```bash
dbt build --select marts.reporting
python dashboard/export_extracts.py
git status --short dashboard/extracts
```

No output from the last command means the data has not changed. `manifest.json` holds the row
count and a hash of each file.

## Republish after a change

1. Regenerate the extracts and commit them.
2. Open `fennmark_dashboard.twbx` in Tableau Desktop Public Edition.
3. Data, then each data source, then Refresh.
4. Check the figures in `docs/dbt_notes.md` (week 12) against the dashboard.
5. Save to Tableau Public, under the same name, so the link stays the same.

The backend data is generated and seeded from Google's public GA4 sample; see the main README.
