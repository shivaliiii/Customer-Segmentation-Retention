# 04_segments.R ------------------------------------------------------------
# Clusters -> business segments.
# Four segments come straight from the k-means clusters. A fifth one is a
# business overlay: households in the top half of 9-month spend whose activity
# is fading (no trip in the last 3+ weeks, OR under 20% of their spend in Jul-Sep
# when a steady shopper would have ~33%). k-means can't see this group because
# it sits inside the two big clusters, but it's the group a win-back budget is for.

value_cut <- median(customers$monetary)

customers <- customers %>%
  mutate(
    at_risk = monetary >= value_cut & (recency > 21 | q3_share < 0.20),
    segment = case_when(
      at_risk         ~ "High-value drifting",
      cluster == "1"  ~ "Loyal core",
      cluster == "2"  ~ "Deal-savvy fresh shoppers",
      cluster == "3"  ~ "Fuel & store-brand stop-ins",
      cluster == "4"  ~ "Occasional drugstore-run shoppers"),
    segment = factor(segment, levels = c("Loyal core", "Deal-savvy fresh shoppers",
                                         "High-value drifting",
                                         "Fuel & store-brand stop-ins",
                                         "Occasional drugstore-run shoppers")))

seg_colors <- setNames(c(col_navy, col_teal, col_coral, col_gold, col_plum), levels(customers$segment))

profile_table <- function(df, group) {
  df %>%
    group_by({{ group }}) %>%
    summarise(
      households      = n(),
      pct             = n() / nrow(df),
      recency_med     = median(recency),
      frequency_med   = median(frequency),
      monetary_med    = median(monetary),
      avg_basket_med  = median(avg_basket),
      categories_med  = median(category_count),
      discount_rate   = median(discount_rate),
      coupon_rate     = mean(coupon_rate),
      private_share   = median(private_share),
      fresh_share     = median(fresh_share),
      drug_gm_share   = median(drug_gm_share),
      fuel_share      = mean(fuel_share),
      q3_share        = median(q3_share),
      PC1 = mean(PC1), PC2 = mean(PC2), PC3 = mean(PC3),
      family_size     = mean(family_size, na.rm = TRUE),
      n_with_demo     = sum(has_demo),
      return_rate     = mean(retained),
      total_spend     = sum(monetary),
      .groups = "drop") %>%
    mutate(spend_share = total_spend / sum(total_spend))
}

cluster_profile <- profile_table(customers, cluster)
segment_profile <- profile_table(customers, segment)

write_csv(customers %>% select(household_id, cluster, segment, at_risk),
          "output/household_segments.csv")
