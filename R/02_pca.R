# 02_pca.R -----------------------------------------------------------------
# PCA on standardized behavior variables.
# Skewed counts/dollars are logged. monetary is left OUT of the PCA on purpose:
# monetary = frequency x avg_basket, so on the log scale it's an exact linear
# combination of two variables already in here (it would just be double counting).

pca_vars <- c("log_recency", "log_frequency", "log_avg_basket", "log_diversity",
              "category_count", "discount_rate", "coupon_rate", "private_share",
              "fresh_share", "drug_gm_share", "fuel_share", "q3_share")

customers <- customers %>%
  mutate(log_recency    = log1p(recency),
         log_frequency  = log(frequency),
         log_monetary   = log(monetary),
         log_avg_basket = log(avg_basket),
         log_diversity  = log(product_diversity))

pca_fit <- prcomp(customers[, pca_vars], center = TRUE, scale. = TRUE)

# PCA signs are arbitrary -> flip so the components read in a natural direction
# PC1 up = more engaged, PC2 up = more fuel, PC3 up = more drug/GM
flip_to <- c(PC1 = "log_frequency", PC2 = "fuel_share", PC3 = "drug_gm_share")
for (pc in names(flip_to)) {
  if (pca_fit$rotation[flip_to[[pc]], pc] < 0) {
    pca_fit$rotation[, pc] <- -pca_fit$rotation[, pc]
    pca_fit$x[, pc]        <- -pca_fit$x[, pc]
  }
}

pca_variance <- tibble(
  component  = paste0("PC", seq_along(pca_fit$sdev)),
  eigenvalue = pca_fit$sdev^2,
  prop       = eigenvalue / sum(eigenvalue),
  cumulative = cumsum(prop)) %>%
  mutate(component = factor(component, levels = component))

pca_loadings <- as_tibble(pca_fit$rotation[, 1:5], rownames = "variable")

pc_scores <- as_tibble(pca_fit$x[, 1:5])
customers <- bind_cols(customers %>% select(-any_of(names(pc_scores))), pc_scores)

n_pcs_kmeans <- 3   # PC1-PC3: the three components with a clear story (see report)
