# 05_logistic.R ------------------------------------------------------------
# P(household buys at least once in Oct-Dec | what we knew on Sep 30)

behavior_vars <- c("log_recency", "log_frequency", "log_avg_basket", "log_diversity",
                   "category_count", "discount_rate", "coupon_rate", "private_share",
                   "fresh_share", "drug_gm_share", "fuel_share", "q3_share")

f_small   <- retained ~ log_recency + log_frequency + q3_share
f_full    <- reformulate(behavior_vars, response = "retained")
f_pca     <- retained ~ PC1 + PC2 + PC3 + PC4 + PC5
f_cluster <- update(f_full, . ~ . + cluster)

model_formulas <- list(
  "M0: recency + frequency + trend" = f_small,
  "M1: all behavior variables"      = f_full,
  "M2: PC1-PC5 scores only"         = f_pca,
  "M3: M1 + k-means cluster"        = f_cluster)

# ---- 70/30 split, stratified on the outcome -------------------------------
set.seed(seed)
split_ids <- customers %>%
  group_by(retained) %>%
  slice_sample(prop = 0.7) %>%
  pull(household_id)
train <- customers %>% filter(household_id %in% split_ids)
test  <- customers %>% filter(!household_id %in% split_ids)

fits <- map(model_formulas, ~ glm(.x, data = train, family = binomial))

brier   <- function(y, p) mean((y - p)^2)
logloss <- function(y, p) { p <- pmin(pmax(p, 1e-6), 1 - 1e-6); -mean(y * log(p) + (1 - y) * log(1 - p)) }

model_comparison <- imap_dfr(fits, function(fit, name) {
  p <- predict(fit, newdata = test, type = "response")
  tibble(model = name,
         n_coef   = length(coef(fit)),
         AIC      = AIC(fit),
         test_AUC = as.numeric(auc(roc(test$retained, p, quiet = TRUE))),
         test_Brier   = brier(test$retained, p),
         test_logloss = logloss(test$retained, p))
})

# M0 does as well as M1 on held-out data with 3 variables instead of 12 -> final model
final_fit <- fits[["M0: recency + frequency + trend"]]
test$p_hat <- predict(final_fit, newdata = test, type = "response")
roc_test   <- roc(test$retained, test$p_hat, quiet = TRUE)
auc_ci     <- ci.auc(roc_test)

# ---- cutoff: pick on TRAINING data (Youden), then apply to test -------------
train_p    <- predict(final_fit, type = "response")
youden_cut <- coords(roc(train$retained, train_p, quiet = TRUE), "best",
                     best.method = "youden", ret = "threshold")$threshold[1]

cutoff_metrics <- function(y, p, cut) {
  pred <- as.integer(p >= cut)
  tp <- sum(pred == 1 & y == 1); tn <- sum(pred == 0 & y == 0)
  fp <- sum(pred == 1 & y == 0); fn <- sum(pred == 0 & y == 1)
  tibble(cutoff = cut, accuracy = (tp + tn) / length(y),
         sensitivity = tp / (tp + fn),      # returners correctly flagged as returning
         specificity = tn / (tn + fp),      # non-returners correctly flagged (churn catch rate)
         precision   = tp / (tp + fp),      # PPV for "will return"
         npv         = tn / (tn + fn),      # of the households flagged "won't return", share that really didn't
         flagged_churn = sum(pred == 0))
}

base_rate <- mean(train$retained)
cutoff_table <- map_dfr(c(0.5, base_rate, youden_cut),
                        ~ cutoff_metrics(test$retained, test$p_hat, .x)) %>%
  mutate(rule = c("0.50 (default)", "training base rate", "Youden (training)"),
         .before = 1)

conf_mat <- table(Predicted = ifelse(test$p_hat >= youden_cut, "Return", "No return"),
                  Actual    = ifelse(test$retained == 1, "Return", "No return"))

calib_test <- test %>%
  mutate(bin = ntile(p_hat, 10)) %>%
  group_by(bin) %>%
  summarise(mean_pred = mean(p_hat), obs_rate = mean(retained), n = n(), .groups = "drop")

# ---- out-of-fold predictions for EVERY household (10-fold CV) --------------
# The test set only has ~40 non-returners, too few to judge each segment, and the
# budget needs a fair predicted probability for every household, so each household
# is scored by a model that never saw it.
set.seed(seed)
customers$fold <- sample(rep(1:10, length.out = nrow(customers)))
customers$p_oof <- NA_real_
for (f in 1:10) {
  fit_f <- glm(f_small, data = customers %>% filter(fold != f), family = binomial)
  idx   <- customers$fold == f
  customers$p_oof[idx] <- predict(fit_f, newdata = customers[idx, ], type = "response")
}

segment_performance <- customers %>%
  group_by(segment) %>%
  summarise(households = n(), non_returners = sum(retained == 0),
            observed_return = mean(retained), predicted_return = mean(p_oof),
            AUC = if (n_distinct(retained) == 2)
              as.numeric(auc(roc(retained, p_oof, quiet = TRUE))) else NA_real_,
            churn_caught_at_youden = sum(p_oof < youden_cut & retained == 0) / sum(retained == 0),
            .groups = "drop")

overall_oof_auc <- as.numeric(auc(roc(customers$retained, customers$p_oof, quiet = TRUE)))

# ---- multicollinearity ------------------------------------------------------
vif_full    <- vif(fits[["M1: all behavior variables"]])
vif_final   <- vif(final_fit)
vif_pca     <- vif(fits[["M2: PC1-PC5 scores only"]])
vif_cluster <- vif(fits[["M3: M1 + k-means cluster"]])   # GVIF for the factor

# ---- demographics check ------------------------------------------------------
# Only ~1/3 of households filled in demographics, and they are mostly heavy
# shoppers. Look at how many non-returners even exist in that group before
# trying to model with family_size.
demo_check <- customers %>%
  group_by(has_demo) %>%
  summarise(households = n(), non_returners = sum(retained == 0),
            return_rate = mean(retained), median_spend = median(monetary),
            .groups = "drop")
demo_by_size <- customers %>%
  filter(has_demo) %>%
  count(family_size, retained) %>%
  pivot_wider(names_from = retained, values_from = n, values_fill = 0,
              names_prefix = "retained_")
