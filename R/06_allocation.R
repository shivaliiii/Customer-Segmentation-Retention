# 06_allocation.R ----------------------------------------------------------
# Segment economics + the $1,000,000 allocation.
# Assumption: the ~2,400 panel households stand in for the full customer base,
# so the allocation is really about SHARES of the budget; "per household" dollars
# are only for comparing segments, not literal spend per panel household.

segment_economics <- customers %>%
  group_by(segment) %>%
  summarise(
    households       = n(),
    pct_households   = n() / nrow(customers),
    pred_return      = mean(p_oof),
    observed_return  = mean(retained),
    median_9mo_spend = median(monetary),
    total_9mo_spend  = sum(monetary),
    # expected Q4 revenue lost if each household's quarter is "on/off" by P(return)
    q4_revenue_at_risk = sum((1 - p_oof) * monetary / 3),
    # how far Jul-Sep spend fell below the household's own 9-month pace
    q3_spend_gap     = sum(pmax(monetary / 3 - q3_share * monetary, 0)),
    .groups = "drop") %>%
  mutate(spend_share = total_9mo_spend / sum(total_9mo_spend))

budget <- tribble(
  ~segment,                          ~allocation, ~action,
  "Loyal core",                      250000, "Loyalty perks: personalized offers on items they already buy, early access, points multipliers. No blanket discounts.",
  "Deal-savvy fresh shoppers",       350000, "Targeted fresh coupons + 'spend $X, get $Y' basket builders to win an extra trip each month.",
  "High-value drifting",             220000, "Win-back offers sized to past spend, triggered when weekly spend drops; measured against a holdout.",
  "Fuel & store-brand stop-ins",      50000, "Fuel-to-store test: fuel-point bonus when they also buy groceries that week.",
  "Occasional drugstore-run shoppers",130000, "Automated app/email refill and essentials reminders, one seasonal coupon.") %>%
  mutate(segment = factor(segment, levels = levels(customers$segment)))

stopifnot(sum(budget$allocation) == 1e6)

budget_table <- segment_economics %>%
  left_join(budget, by = "segment") %>%
  mutate(pct_budget = allocation / sum(allocation),
         per_household = allocation / households)

write_csv(budget_table, "output/budget_table.csv")
