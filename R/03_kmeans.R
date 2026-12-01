# 03_kmeans.R --------------------------------------------------------------
# k-means on PC1-PC3 scores. Compare k = 2..6 before choosing.

km_input <- as.matrix(customers[, paste0("PC", 1:n_pcs_kmeans)])
km_dist  <- dist(km_input)

# adjusted Rand index: 1 = two clusterings agree perfectly, 0 = chance agreement
adj_rand <- function(a, b) {
  tab <- table(a, b); n <- sum(tab)
  idx <- sum(choose(tab, 2))
  ra  <- sum(choose(rowSums(tab), 2)); cb <- sum(choose(colSums(tab), 2))
  expected <- ra * cb / choose(n, 2)
  (idx - expected) / ((ra + cb) / 2 - expected)
}

k_diagnostics <- map_dfr(2:6, function(k) {
  set.seed(seed)
  fit <- kmeans(km_input, centers = k, nstart = 50, iter.max = 100)
  sil <- mean(silhouette(fit$cluster, km_dist)[, "sil_width"])
  # stability 1: single random starts vs. the nstart = 50 solution
  ari_single <- map_dbl(1:20, function(s) {
    set.seed(1000 + s)
    adj_rand(fit$cluster, kmeans(km_input, k, nstart = 1, iter.max = 100)$cluster)
  })
  # stability 2: re-run the full nstart = 50 procedure with 10 other seeds
  ari_full <- map_dbl(1:10, function(s) {
    set.seed(2000 + s)
    adj_rand(fit$cluster, kmeans(km_input, k, nstart = 50, iter.max = 100)$cluster)
  })
  tibble(k = k,
         tot_withinss    = fit$tot.withinss,
         avg_silhouette  = sil,
         smallest_pct    = min(fit$size) / length(fit$cluster),
         sizes           = paste(sort(fit$size, decreasing = TRUE), collapse = " / "),
         ari_single_start = mean(ari_single),
         ari_nstart50     = mean(ari_full))
})

k_final <- 4
set.seed(seed)
km_fit <- kmeans(km_input, centers = k_final, nstart = 50, iter.max = 100)

# relabel clusters 1..4 by median spend (highest = 1) so numbering is stable
cluster_order <- customers %>%
  mutate(raw = km_fit$cluster) %>%
  group_by(raw) %>% summarise(m = median(monetary)) %>%
  arrange(desc(m)) %>% mutate(cluster = row_number())
customers <- customers %>%
  mutate(cluster = factor(cluster_order$cluster[match(km_fit$cluster, cluster_order$raw)]))

km_silhouette <- silhouette(as.integer(customers$cluster), km_dist)
