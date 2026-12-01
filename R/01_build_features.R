# 01_build_features.R -----------------------------------------------------
# Turns transaction-level data into ONE ROW PER HOUSEHOLD.
#   features: Jan 1 - Sep 30, 2017   outcome: any purchase Oct 1 - Dec 31, 2017

data(demographics)
data(products)

# Full transaction file (~1.47M rows). transactions_sample only has 75,000 rows
# spread over the whole year, which leaves most households with a handful of
# rows in each window, so recency/frequency get very noisy. To use the sample
# instead, swap the line below for:  data(transactions_sample); transactions <- transactions_sample
transactions <- get_transactions()

# ---- product roll-up: departments -> 5 shopping "missions" ----------------
fresh_depts <- c("PRODUCE", "MEAT", "MEAT-PCKGD", "DELI", "SEAFOOD",
                 "SEAFOOD-PCKGD", "PASTRY", "FLORAL")

products_rolled <- products %>%
  mutate(dept_group = case_when(
    department %in% fresh_depts                          ~ "fresh",
    department == "GROCERY"                              ~ "grocery",
    department %in% c("DRUG GM", "COSMETICS", "NUTRITION") ~ "drug_gm",
    department %in% c("FUEL", "KIOSK-GAS")               ~ "fuel",
    TRUE                                                 ~ "other"),
    private_label = brand == "Private") %>%
  select(product_id, product_category, dept_group, private_label)

feature_tx <- transactions %>%
  filter(transaction_timestamp >= feature_start,
         transaction_timestamp <  cutoff_date) %>%
  left_join(products_rolled, by = "product_id")

holdout_ids <- transactions %>%
  filter(transaction_timestamp >= cutoff_date,
         transaction_timestamp <  holdout_end) %>%
  distinct(household_id) %>%
  pull(household_id)

# ---- household features ----------------------------------------------------
share <- function(x, total) ifelse(total > 0, x / total, 0)

customers <- feature_tx %>%
  group_by(household_id) %>%
  summarise(
    last_purchase     = max(transaction_timestamp),
    first_purchase    = min(transaction_timestamp),
    frequency         = n_distinct(basket_id),
    monetary          = sum(sales_value),
    product_diversity = n_distinct(product_id),
    category_count    = n_distinct(product_category, na.rm = TRUE),
    # retail_disc is the loyalty-card / shelf discount; share of "full price" saved
    discount_rate     = sum(abs(retail_disc)) / (sum(sales_value) + sum(abs(retail_disc))),
    # share of line items where a manufacturer coupon was used
    coupon_rate       = mean(coupon_disc != 0),
    private_share     = share(sum(sales_value[private_label %in% TRUE]), sum(sales_value)),
    fresh_share       = share(sum(sales_value[dept_group %in% "fresh"]),   sum(sales_value)),
    drug_gm_share     = share(sum(sales_value[dept_group %in% "drug_gm"]), sum(sales_value)),
    fuel_share        = share(sum(sales_value[dept_group %in% "fuel"]),    sum(sales_value)),
    # share of 9-month spend that happened in Jul-Sep. ~0.33 = steady,
    # well below 0.33 = spending is fading going into the holdout
    q3_share          = share(sum(sales_value[transaction_timestamp >=
                                    as.POSIXct("2017-07-01", tz = "UTC")]), sum(sales_value)),
    .groups = "drop") %>%
  filter(monetary > 0) %>%
  mutate(
    recency    = as.numeric(difftime(cutoff_date, last_purchase,  units = "days")),
    tenure     = as.numeric(difftime(cutoff_date, first_purchase, units = "days")),
    avg_basket = monetary / frequency,
    retained   = as.integer(household_id %in% holdout_ids))

# ---- demographics (only ~1/3 of households have them) ----------------------
customers <- customers %>%
  left_join(demographics %>%
              transmute(household_id,
                        family_size = as.numeric(str_remove(as.character(household_size), "\\+")),
                        kids        = as.numeric(str_remove(as.character(kids_count), "\\+")),
                        age, income),
            by = "household_id") %>%
  mutate(has_demo = !is.na(family_size))

write_csv(customers %>% select(-last_purchase, -first_purchase),
          "output/customer_features.csv")
