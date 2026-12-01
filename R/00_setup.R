# 00_setup.R ---------------------------------------------------------------
# Packages, constants, colors and the shared plot theme used by every script.

# install.packages(c("completejourney", "tidyverse", "factoextra", "cluster",
#                    "pROC", "car", "patchwork", "ragg", "systemfonts"))

suppressPackageStartupMessages({
  library(completejourney)
  library(tidyverse)
  library(factoextra)
  library(cluster)
  library(pROC)
  library(car)
})

# Time windows (the transaction data covers calendar year 2017)
feature_start <- as.POSIXct("2017-01-01", tz = "UTC")
cutoff_date   <- as.POSIXct("2017-10-01", tz = "UTC")  # end of feature period
holdout_end   <- as.POSIXct("2018-01-01", tz = "UTC")  # end of holdout period

seed <- 167
dir.create("output", showWarnings = FALSE)

# ---- colors ---------------------------------------------------------------
# One color per segment, used in every chart (checked for colorblind separation)
col_ink   <- "#1B2333"; col_muted <- "#7A8599"; col_rule <- "#E3E7EE"
col_navy  <- "#2B59C3"; col_teal  <- "#159A8C"; col_coral <- "#E4572E"
col_gold  <- "#E9A23B"; col_plum  <- "#8E5BA8"

pal <- c(col_navy, col_teal, col_coral, col_gold, col_plum)
cluster_colors <- c(`1` = col_navy, `2` = col_teal, `3` = col_gold, `4` = col_plum)

# ---- fonts ------------------------------------------------------------------
# Bundled in assets/fonts so plots look the same on any computer
font_body <- "sans"; font_head <- "sans"
if (requireNamespace("systemfonts", quietly = TRUE) && dir.exists("assets/fonts")) {
  fdir <- "assets/fonts"
  try({
    systemfonts::register_font("Inter P3",
      plain = file.path(fdir, "Inter_400Regular.ttf"), bold = file.path(fdir, "Inter_600SemiBold.ttf"),
      italic = file.path(fdir, "Inter_400Regular.ttf"), bolditalic = file.path(fdir, "Inter_600SemiBold.ttf"))
    systemfonts::register_font("Fraunces P3",
      plain = file.path(fdir, "Fraunces_600SemiBold.ttf"), bold = file.path(fdir, "Fraunces_700Bold.ttf"),
      italic = file.path(fdir, "Fraunces_600SemiBold.ttf"), bolditalic = file.path(fdir, "Fraunces_700Bold.ttf"))
    font_body <- "Inter P3"; font_head <- "Fraunces P3"
  }, silent = TRUE)
}

# All chart text is one size (txt_pt). Every figure is drawn 8.6in wide and shown
# at the same width, so chart text matches the report's body text (~16px).
txt_pt   <- 13.5
txt_size <- txt_pt / ggplot2::.pt   # same size for geom_text labels

theme_p3 <- function() {
  theme_minimal(base_size = txt_pt, base_family = font_body) +
    theme(
      text               = element_text(color = col_ink, size = txt_pt),
      plot.title         = element_text(family = font_head, size = txt_pt * 1.3, face = "plain",
                                        margin = margin(b = 4)),
      plot.subtitle      = element_text(color = "#4A5468", size = txt_pt, margin = margin(b = 12),
                                        lineheight = 1.2),
      plot.caption       = element_text(color = col_muted, size = txt_pt, hjust = 0, margin = margin(t = 10)),
      plot.title.position = "plot", plot.caption.position = "plot",
      panel.grid.minor   = element_blank(),
      panel.grid.major   = element_line(color = "#EDF0F5", linewidth = 0.35),
      axis.title         = element_text(color = "#4A5468", size = txt_pt),
      axis.text          = element_text(color = "#4A5468", size = txt_pt),
      legend.position    = "top", legend.justification = "left",
      legend.title       = element_text(size = txt_pt, color = "#4A5468"),
      legend.text        = element_text(size = txt_pt),
      strip.text         = element_text(face = "bold", hjust = 0, size = txt_pt, color = col_ink),
      plot.margin        = margin(12, 16, 10, 12),
      plot.background    = element_rect(fill = "white", color = NA))
}

src_caption <- "Source: dunnhumby Complete Journey (2017), 2,446 households"
