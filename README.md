# Project 3: Customer Segmentation, Retention Modeling & Marketing Allocation

Math 167R · Shivali Garg
### 👉 [View the full interactive report](https://shivaliiii.github.io/Customer-Segmentation-Retention/project3_report.html)
This project uses the dunnhumby **Complete Journey** data to answer three questions for a retailer: what kinds of customers it has, which ones will come back, and how to split a $1,000,000 marketing budget between them.

- **Features:** Jan 1 – Sep 30, 2017, one row per household (2,446 households).
- **Outcome:** `retained` = 1 if the household bought anything Oct 1 – Dec 31, 2017. 94.2% did.
- **Methods:** PCA → k-means (k = 4 on PC1–PC3) → 5 business segments → logistic regression → budget allocation.

## Main results

| Segment | Households | Return rate | Median 9-mo spend | Budget |
|---|---:|---:|---:|---:|
| Loyal core | 1,138 | 99.6% | $1,893 | $250,000 (25%) |
| Deal-savvy fresh shoppers | 703 | 90.8% | $382 | $350,000 (35%) |
| High-value drifting | 164 | 95.7% | $1,418 | $220,000 (22%) |
| Fuel & store-brand stop-ins | 100 | 89.0% | $269 | $50,000 (5%) |
| Occasional drugstore-run shoppers | 341 | 84.2% | $193 | $130,000 (13%) |

The final logistic model uses only log recency, log frequency, and the share of spend in Jul–Sep. Its test AUC is 0.885, as good as the 12-variable model. Adding PCA scores or clusters didn't improve it.

## Files

```
project3/
├── project3_report.qmd      # Quarto report (sources the scripts in R/)
├── project3_report.html     # rendered report
├── run_all.R                # runs the whole analysis without the report
├── assets/
│   ├── custom.scss          # report theme (colors, layout, cards, tables)
│   ├── fonts.css            # loads the bundled fonts
│   └── fonts/               # Inter, Fraunces, JetBrains Mono (SIL Open Font License)
├── R/
│   ├── 00_setup.R           # packages, dates, seed, plot theme
│   ├── 01_build_features.R  # transactions -> one row per household + outcome
│   ├── 02_pca.R             # PCA, explained variance, loadings
│   ├── 03_kmeans.R          # k = 2..6 diagnostics, final k = 4
│   ├── 04_segments.R        # clusters -> 5 business segments + profiles
│   ├── 05_logistic.R        # train/test split, model comparison, metrics, VIF
│   └── 06_allocation.R      # segment economics + $1M budget table
└── output/                  # CSVs written by the scripts
    ├── customer_features.csv
    ├── household_segments.csv
    └── budget_table.csv
```

## How to reproduce

1. Install R (4.3 or newer) and Quarto.
2. Install the packages:
   ```r
   install.packages(c("completejourney", "tidyverse", "factoextra", "cluster",
                      "pROC", "car", "patchwork", "kableExtra", "ragg",
                      "systemfonts", "rmarkdown"))
   ```
3. From the project folder, either:
   - run the analysis only: `source("run_all.R")`, or
   - build the report: `quarto render project3_report.qmd`
4. `get_transactions()` downloads the full transaction file (about 1.47M rows), so the first run needs internet and takes a minute.

The fonts are bundled in `assets/fonts`, so the report and the charts look the same on any computer, even offline.

Everything random uses `seed <- 167`, so the clusters, the train/test split and the CV folds come out the same every time.

**Note on the data:** the project template loads `transactions_sample` (75k rows). The analysis uses the full `get_transactions()` file from the same package, because the sample is too thin to measure recency and frequency over a 9-month window. To switch back, edit the one marked line in `R/01_build_features.R`.

## How the git repo is structured

- `main` holds the final, working version of everything above.
- Each script in `R/` is one step of the pipeline, and the commits follow those steps: feature building → PCA → k-means → segments → logistic model → allocation → report and README.
- `output/` CSVs and the rendered HTML are committed so the results can be viewed without running R.
