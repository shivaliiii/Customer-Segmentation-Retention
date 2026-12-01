# run_all.R ----------------------------------------------------------------
# Runs the whole analysis from the project folder (open project3.Rproj first,
# or setwd() to this folder). Outputs go to output/.

scripts <- c("R/00_setup.R", "R/01_build_features.R", "R/02_pca.R",
             "R/03_kmeans.R", "R/04_segments.R", "R/05_logistic.R",
             "R/06_allocation.R")
for (s in scripts) {
  message("Running ", s)
  source(s)
}

message("Done. Households: ", nrow(customers),
        " | final model test AUC: ", round(model_comparison$test_AUC[1], 3))
print(budget_table %>% select(segment, households, pred_return, median_9mo_spend,
                              allocation, pct_budget))
