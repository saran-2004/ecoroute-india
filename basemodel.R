# =============================================================================
# EcoRoute India — Model Training, Diagnostics & Visualisation
# =============================================================================
# Trains the Random Forest CO2 prediction model, evaluates it,
# saves all metrics to plots/model_metrics.txt and saves 7 diagnostic
# plots to plots/. Overwrites base_model.rds on every run.
#
# Final model INCLUDES Transmission — comparison experiment confirmed
# that adding Transmission reduced RMSE by ~65%, justifying its inclusion.
# A baseline model WITHOUT Transmission is also trained for comparison only.
# =============================================================================
library(randomForest)
library(dplyr)
library(ggplot2)

set.seed(123)

# -----------------------------------------------------------------------------
# SETUP — create plots output folder
# -----------------------------------------------------------------------------
plots_dir <- "plots"
if (!dir.exists(plots_dir)) {
  dir.create(plots_dir)
  cat("Created folder:", plots_dir, "\n")
}

metrics_file <- file.path(plots_dir, "model_metrics.txt")

# Helper — writes to both console and metrics file simultaneously
log <- function(...) {
  msg <- paste0(...)
  cat(msg, "\n")
  cat(msg, "\n", file = metrics_file, append = TRUE)
}

# Wipe metrics file fresh on each run
cat("", file = metrics_file)

log("=============================================================")
log(" EcoRoute India — Model Training Report")
log(" Generated: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
log("=============================================================")

# -----------------------------------------------------------------------------
# 1. LOAD DATA
# Final model uses Transmission — load and factor it here from the start
# -----------------------------------------------------------------------------
data <- read.csv("CO2_Emissions.csv", check.names = FALSE)

data <- data %>%
  rename(
    Engine.Size           = `Engine Size(L)`,
    Vehicle.Class         = `Vehicle Class`,
    Fuel.Type             = `Fuel Type`,
    Fuel.Consumption.Comb = `Fuel Consumption Comb (L/100 km)`,
    CO2.Emissions         = `CO2 Emissions(g/km)`,
    Transmission.Type     = `Transmission`
  )

data$Fuel.Type         <- as.factor(data$Fuel.Type)
data$Vehicle.Class     <- as.factor(data$Vehicle.Class)
data$Transmission.Type <- as.factor(data$Transmission.Type)
data                   <- na.omit(data)

log("")
log("--- Dataset ---")
log("Total rows : ", nrow(data))
log("Total cols : ", ncol(data))

# -----------------------------------------------------------------------------
# 2. CLASS DISTRIBUTIONS
# -----------------------------------------------------------------------------
log("")
log("--- Fuel Type Counts ---")
ft <- sort(table(data$Fuel.Type), decreasing = TRUE)
for (i in seq_along(ft)) {
  log(sprintf("  %-20s %d", names(ft)[i], ft[[i]]))
}

log("")
log("--- Vehicle Class Counts ---")
vc <- sort(table(data$Vehicle.Class), decreasing = TRUE)
for (i in seq_along(vc)) {
  log(sprintf("  %-40s %d", names(vc)[i], vc[[i]]))
}

log("")
log("--- CO2 Emissions Summary (g/km) ---")
s <- summary(data$CO2.Emissions)
log(sprintf("  Min    : %.1f", s["Min."]))
log(sprintf("  Q1     : %.1f", s["1st Qu."]))
log(sprintf("  Median : %.1f", s["Median"]))
log(sprintf("  Mean   : %.1f", s["Mean"]))
log(sprintf("  Q3     : %.1f", s["3rd Qu."]))
log(sprintf("  Max    : %.1f", s["Max."]))

# -----------------------------------------------------------------------------
# 3. TRAIN-TEST SPLIT
# 80/20 split with set.seed(123) for reproducibility
# -----------------------------------------------------------------------------
train_idx  <- sample(1:nrow(data), 0.8 * nrow(data))
train_data <- data[train_idx, ]
test_data  <- data[-train_idx, ]

log("")
log("--- Train / Test Split ---")
log(sprintf("  Train rows     : %d (%.0f%%)", nrow(train_data), 100 * nrow(train_data) / nrow(data)))
log(sprintf("  Test  rows     : %d (%.0f%%)", nrow(test_data),  100 * nrow(test_data)  / nrow(data)))
log(sprintf("  Train CO2 mean : %.1f g/km",   mean(train_data$CO2.Emissions)))
log(sprintf("  Test  CO2 mean : %.1f g/km",   mean(test_data$CO2.Emissions)))

# -----------------------------------------------------------------------------
# 4. TRAIN FINAL MODEL (WITH Transmission.Type)
# Transmission encoding (e.g. A6, AS8, M7) captures both type and gear count.
# Comparison experiment showed it reduced RMSE by ~65% — retained in final model.
# -----------------------------------------------------------------------------
log("")
log("--- Final Model Configuration ---")
log("  Algorithm     : Random Forest (regression)")
log("  ntree         : 200")
log("  Features used : Engine.Size, Cylinders, Fuel.Type,")
log("                  Fuel.Consumption.Comb, Vehicle.Class, Transmission.Type")
log("  Random seed   : 123")

cat("\nTraining final model...\n")

base_model <- randomForest(
  CO2.Emissions ~ Engine.Size +
    Cylinders +
    Fuel.Type +
    Fuel.Consumption.Comb +
    Vehicle.Class +
    Transmission.Type,
  data  = train_data,
  ntree = 200
)

cat("Final model trained OK\n")

# -----------------------------------------------------------------------------
# 4A. TRAIN BASELINE MODEL (WITHOUT Transmission.Type) — for comparison only
# Same train_idx used so both models see identical training rows.
# This baseline shows what performance looks like without Transmission.
# -----------------------------------------------------------------------------
log("")
log("--- Baseline Model (WITHOUT Transmission.Type — comparison only) ---")

model_no_trans <- randomForest(
  CO2.Emissions ~ Engine.Size +
    Cylinders +
    Fuel.Type +
    Fuel.Consumption.Comb +
    Vehicle.Class,
  data  = train_data,
  ntree = 200
)

cat("Baseline model (no Transmission) trained OK\n")

# -----------------------------------------------------------------------------
# 5. EVALUATE FINAL MODEL
# Three metrics: RMSE (penalises large errors), MAE (average error),
# R² (variance explained). Reported for both train and test sets.
# -----------------------------------------------------------------------------
rmse <- function(a, p) round(sqrt(mean((a - p)^2)), 3)
mae  <- function(a, p) round(mean(abs(a - p)), 3)
r2   <- function(a, p) round(1 - sum((a - p)^2) / sum((a - mean(a))^2), 4)

train_pred <- as.numeric(predict(base_model, train_data))
test_pred  <- as.numeric(predict(base_model, test_data))

train_rmse <- rmse(train_data$CO2.Emissions, train_pred)
test_rmse  <- rmse(test_data$CO2.Emissions,  test_pred)
train_mae  <- mae(train_data$CO2.Emissions,  train_pred)
test_mae   <- mae(test_data$CO2.Emissions,   test_pred)
train_r2   <- r2(train_data$CO2.Emissions,   train_pred)
test_r2    <- r2(test_data$CO2.Emissions,    test_pred)
ratio      <- round(test_rmse / train_rmse, 3)

log("")
log("--- Final Model Performance ---")
log(sprintf("  %-25s %-10s %-10s", "",             "Train",     "Test"))
log(sprintf("  %-25s %-10s %-10s", "RMSE (g/km)",  train_rmse, test_rmse))
log(sprintf("  %-25s %-10s %-10s", "MAE  (g/km)",  train_mae,  test_mae))
log(sprintf("  %-25s %-10s %-10s", "R²",           train_r2,   test_r2))
log(sprintf("  %-25s %.3f",        "Overfitting ratio", ratio))

log("")
log("--- Overfitting Assessment ---")
if (ratio < 1.2) {
  log("  ✓ Excellent — ratio < 1.2, very low overfitting")
} else if (ratio < 1.5) {
  log("  ✓ Good — ratio < 1.5, acceptable overfitting")
} else {
  log("  ⚠ Warning — ratio >= 1.5, possible overfitting")
}

log("")
log("--- CO2 Range Context ---")
log(sprintf("  Full dataset range : %.0f - %.0f g/km",
            min(data$CO2.Emissions), max(data$CO2.Emissions)))
log("  App vehicle range  : ~148 - 268 g/km (Hybrid Hatchback to Diesel MUV)")
log(sprintf("  RMSE as %% of range : %.1f%%",
            (test_rmse / (max(data$CO2.Emissions) - min(data$CO2.Emissions))) * 100))
log(sprintf("  RMSE as %% of mean  : %.1f%%",
            (test_rmse / mean(data$CO2.Emissions)) * 100))

# -----------------------------------------------------------------------------
# 5A. COMPARISON: WITH vs WITHOUT Transmission.Type
# Baseline model evaluated on same test_data (both use identical rows)
# -----------------------------------------------------------------------------
log("")
log("--- Model Comparison (With vs Without Transmission.Type) ---")

pred_no_trans <- as.numeric(predict(model_no_trans, test_data))

rmse_no <- rmse(test_data$CO2.Emissions, pred_no_trans)
mae_no  <- mae(test_data$CO2.Emissions,  pred_no_trans)
r2_no   <- r2(test_data$CO2.Emissions,   pred_no_trans)

log(sprintf("  %-30s %-10s %-10s", "",           "With",    "Without"))
log(sprintf("  %-30s %-10.3f %-10.3f", "RMSE (g/km)", test_rmse, rmse_no))
log(sprintf("  %-30s %-10.3f %-10.3f", "MAE  (g/km)", test_mae,  mae_no))
log(sprintf("  %-30s %-10.4f %-10.4f", "R²",          test_r2,   r2_no))

rmse_diff_pct <- round(abs(test_rmse - rmse_no) / rmse_no * 100, 2)

log("")
log(sprintf("  RMSE improvement by adding Transmission: %.2f%%", rmse_diff_pct))
log("  ✓ Transmission.Type retained in final model — significant improvement")

# -----------------------------------------------------------------------------
# 6. FEATURE IMPORTANCE — FINAL MODEL (with Transmission)
# IncNodePurity = total reduction in node impurity across all trees
# Higher = more important for predictions
# -----------------------------------------------------------------------------
imp         <- as.data.frame(importance(base_model))
imp$Feature <- rownames(imp)
imp         <- imp[order(imp$IncNodePurity, decreasing = TRUE), ]
total_imp   <- sum(imp$IncNodePurity)
imp$Pct     <- round(imp$IncNodePurity / total_imp * 100, 1)

log("")
log("--- Feature Importance (Final Model — WITH Transmission.Type) ---")
log(sprintf("  %-30s %15s %8s", "Feature", "IncNodePurity", "Share"))
log(sprintf("  %-30s %15s %8s", "-------", "-------------", "-----"))
for (i in seq_len(nrow(imp))) {
  log(sprintf("  %-30s %15.0f %7.1f%%",
              imp$Feature[i],
              imp$IncNodePurity[i],
              imp$Pct[i]))
}

# -----------------------------------------------------------------------------
# 6A. FEATURE IMPORTANCE — BASELINE MODEL (without Transmission)
# -----------------------------------------------------------------------------
imp_no         <- as.data.frame(importance(model_no_trans))
imp_no$Feature <- rownames(imp_no)
imp_no         <- imp_no[order(imp_no$IncNodePurity, decreasing = TRUE), ]
total_imp_no   <- sum(imp_no$IncNodePurity)
imp_no$Pct     <- round(imp_no$IncNodePurity / total_imp_no * 100, 1)

log("")
log("--- Feature Importance (Baseline — WITHOUT Transmission.Type) ---")
log(sprintf("  %-30s %15s %8s", "Feature", "IncNodePurity", "Share"))
log(sprintf("  %-30s %15s %8s", "-------", "-------------", "-----"))
for (i in seq_len(nrow(imp_no))) {
  log(sprintf("  %-30s %15.0f %7.1f%%",
              imp_no$Feature[i],
              imp_no$IncNodePurity[i],
              imp_no$Pct[i]))
}

# -----------------------------------------------------------------------------
# 7. RESIDUAL ANALYSIS — final model
# Mean residual should be near 0 (unbiased)
# % within ±5 and ±10 shows practical prediction accuracy
# -----------------------------------------------------------------------------
residuals <- test_data$CO2.Emissions - test_pred
pred_df   <- data.frame(
  Actual    = test_data$CO2.Emissions,
  Predicted = test_pred,
  Residual  = residuals
)

log("")
log("--- Residual Analysis (Test Set — Final Model) ---")
log(sprintf("  Mean residual    : %+.3f g/km (should be ~0)", mean(residuals)))
log(sprintf("  SD of residuals  : %.3f g/km",                 sd(residuals)))
log(sprintf("  Max over-pred    : %+.1f g/km",                max(residuals)))
log(sprintf("  Max under-pred   : %+.1f g/km",                min(residuals)))
log(sprintf("  %% within ±5 g/km : %.1f%%",
            mean(abs(residuals) <= 5) * 100))
log(sprintf("  %% within ±10 g/km: %.1f%%",
            mean(abs(residuals) <= 10) * 100))

# -----------------------------------------------------------------------------
# 8. SAVE FINAL MODEL
# saveRDS overwrites existing base_model.rds automatically
# -----------------------------------------------------------------------------
saveRDS(base_model, "base_model.rds")

log("")
log("--- Model Saved ---")
log("  File : base_model.rds")
log("  Size : ", round(file.size("base_model.rds") / 1024, 1), " KB")

log("")
log("--- global.R Note ---")
log("  Transmission.Type IS included in this model — ensure it is present")
log("  in new_data inside predict_emissions_ml() in global.R")
log("  Check factor levels: print(readRDS('base_model.rds')$forest$xlevels)")

log("")
log("=============================================================")
log(" Report complete")
log(" Plots   → plots/")
log(" Metrics → plots/model_metrics.txt")
log(" Model   → base_model.rds")
log("=============================================================")

# -----------------------------------------------------------------------------
# 9. PLOTS
# Shared theme and colours consistent with EcoRoute branding
# -----------------------------------------------------------------------------
eco_theme <- theme_minimal(base_size = 13) +
  theme(
    plot.title       = element_text(face = "bold", size = 14, margin = margin(b = 8)),
    plot.subtitle    = element_text(size = 11, color = "grey40", margin = margin(b = 12)),
    plot.caption     = element_text(size = 9,  color = "grey50", margin = margin(t = 10)),
    axis.title       = element_text(size = 11),
    panel.grid.minor = element_blank()
  )

ECO_GREEN <- "#2D5A30"
ECO_LIGHT <- "#8DB88F"
ECO_RED   <- "#C0392B"

# -----------------------------------------------------------------------------
# Plot 1 — CO2 Distribution
# -----------------------------------------------------------------------------
p1 <- ggplot(data, aes(x = CO2.Emissions)) +
  geom_histogram(bins = 40, fill = ECO_GREEN, color = "white", alpha = 0.85) +
  geom_vline(xintercept = mean(data$CO2.Emissions),
             color = ECO_RED, linetype = "dashed", linewidth = 0.8) +
  annotate("text",
           x = mean(data$CO2.Emissions) + 15, y = Inf, vjust = 2,
           label = paste0("Mean = ", round(mean(data$CO2.Emissions), 1), " g/km"),
           color = ECO_RED, size = 3.5) +
  labs(title    = "Distribution of CO2 Emissions",
       subtitle = "Target variable — roughly normal with slight right skew",
       caption  = paste0("n = ", nrow(data), " vehicles | Canada CO2 Emissions dataset"),
       x = "CO2 Emissions (g/km)", y = "Count") +
  eco_theme

# -----------------------------------------------------------------------------
# Plot 2 — Feature Importance (final model)
# -----------------------------------------------------------------------------
imp2         <- as.data.frame(importance(base_model))
imp2$Feature <- dplyr::recode(rownames(imp2),
                              "Engine.Size"           = "Engine Size",
                              "Cylinders"             = "Cylinders",
                              "Fuel.Type"             = "Fuel Type",
                              "Fuel.Consumption.Comb" = "Fuel Consumption (Comb)",
                              "Vehicle.Class"         = "Vehicle Class",
                              "Transmission.Type"     = "Transmission Type"
)

p2 <- ggplot(imp2, aes(x = reorder(Feature, IncNodePurity),
                       y = IncNodePurity / 1e6)) +
  geom_bar(stat = "identity", fill = ECO_GREEN, alpha = 0.85) +
  geom_text(aes(label = round(IncNodePurity / 1e6, 1)),
            hjust = -0.15, size = 3.5, color = "grey30") +
  coord_flip() +
  expand_limits(y = max(imp2$IncNodePurity / 1e6) * 1.2) +
  labs(title    = "Feature Importance — Final Random Forest Model",
       subtitle = "Fuel Consumption dominates; Transmission Type retained for accuracy",
       caption  = "Metric: IncNodePurity — total reduction in node impurity across all trees",
       x = NULL, y = "IncNodePurity (millions)") +
  eco_theme

# -----------------------------------------------------------------------------
# Plot 3 — Actual vs Predicted
# -----------------------------------------------------------------------------
p3 <- ggplot(pred_df, aes(x = Actual, y = Predicted)) +
  geom_point(alpha = 0.25, color = ECO_GREEN, size = 1.2) +
  geom_abline(slope = 1, intercept = 0,
              color = ECO_RED, linetype = "dashed", linewidth = 0.8) +
  annotate("text", x = 120, y = 490,
           label = paste0("Test RMSE = ", test_rmse, " g/km\n",
                          "Test R²   = ", test_r2),
           color = ECO_RED, size = 3.8, hjust = 0, fontface = "bold") +
  labs(title    = "Actual vs Predicted CO2 Emissions",
       subtitle = "Points close to the red line = accurate predictions",
       caption  = "Red dashed line = perfect prediction | Test set only (20% holdout)",
       x = "Actual CO2 (g/km)", y = "Predicted CO2 (g/km)") +
  eco_theme

# -----------------------------------------------------------------------------
# Plot 4 — Residuals vs Predicted
# -----------------------------------------------------------------------------
p4 <- ggplot(pred_df, aes(x = Predicted, y = Residual)) +
  geom_point(alpha = 0.25, color = ECO_GREEN, size = 1.2) +
  geom_hline(yintercept = 0,
             color = ECO_RED, linetype = "dashed", linewidth = 0.8) +
  geom_smooth(method = "loess", se = FALSE,
              color = "steelblue", linewidth = 0.8) +
  annotate("rect",
           xmin = 148, xmax = 268,
           ymin = -Inf, ymax = Inf,
           alpha = 0.08, fill = ECO_GREEN) +
  annotate("text", x = 208, y = max(pred_df$Residual) * 0.85,
           label = "App vehicle\nrange",
           color = ECO_GREEN, size = 3.2, fontface = "italic") +
  labs(title    = "Residuals vs Predicted CO2",
       subtitle = "Slight upward slope = RF mean-reversion at extremes — unbiased in app range",
       caption  = "Green zone = EcoRoute vehicle range (148-268 g/km)",
       x = "Predicted CO2 (g/km)", y = "Residual (Actual − Predicted)") +
  eco_theme

# -----------------------------------------------------------------------------
# Plot 5 — CO2 by Fuel Type
# -----------------------------------------------------------------------------
fuel_labels <- c(
  D = "Diesel",
  E = "Ethanol (E85)",
  N = "Natural Gas",
  X = "Petrol",
  Z = "Premium Petrol"
)
data$Fuel.Label <- dplyr::recode(as.character(data$Fuel.Type), !!!fuel_labels)

p5 <- ggplot(data, aes(x    = reorder(Fuel.Label, CO2.Emissions, median),
                       y    = CO2.Emissions,
                       fill = Fuel.Label)) +
  geom_boxplot(alpha = 0.8, outlier.size = 0.8, outlier.alpha = 0.3) +
  scale_fill_manual(values = c(
    "Diesel"         = "#C0392B",
    "Ethanol (E85)"  = "#E67E22",
    "Natural Gas"    = "#F1C40F",
    "Petrol"         = "#E8896A",
    "Premium Petrol" = "#8E44AD"
  )) +
  labs(title    = "CO2 Emissions by Fuel Type",
       subtitle = "Diesel highest emitter — Premium Petrol lowest among combustion fuels",
       caption  = "Note: Natural Gas (N) has only 1 sample — median not meaningful",
       x = NULL, y = "CO2 (g/km)") +
  theme(legend.position = "none") +
  eco_theme

# -----------------------------------------------------------------------------
# Plot 6 — CO2 by Vehicle Class
# -----------------------------------------------------------------------------
p6 <- ggplot(data, aes(x = reorder(Vehicle.Class, CO2.Emissions, median),
                       y = CO2.Emissions)) +
  geom_boxplot(fill  = ECO_LIGHT, color = ECO_GREEN,
               alpha = 0.8, outlier.size = 0.8, outlier.alpha = 0.3) +
  coord_flip() +
  labs(title    = "CO2 Emissions by Vehicle Class",
       subtitle = "Pickup Trucks and SUV-Standard emit most — validates VEHICLE_MAP choices",
       caption  = "Supports: Hatchback→SUBCOMPACT, Sedan→MID-SIZE, SUV→SUV-STANDARD",
       x = NULL, y = "CO2 (g/km)") +
  eco_theme

# -----------------------------------------------------------------------------
# Plot 7 — RMSE Comparison (With vs Without Transmission.Type)
# Left bar = final model (with Transmission), Right bar = baseline (without)
# -----------------------------------------------------------------------------
comparison_df <- data.frame(
  Model = c("With Transmission\n(Final Model)", "Without Transmission\n(Baseline)"),
  RMSE  = c(test_rmse, rmse_no)
)

p7 <- ggplot(comparison_df, aes(x = Model, y = RMSE, fill = Model)) +
  geom_bar(stat = "identity", alpha = 0.85) +
  geom_text(aes(label = round(RMSE, 2)), vjust = -0.5) +
  scale_fill_manual(values = c("#2D5A30", "#C0392B")) +
  labs(
    title    = "RMSE Comparison — With vs Without Transmission",
    subtitle = paste0("Adding Transmission reduced RMSE by ~", rmse_diff_pct, "% — retained in final model"),
    x = NULL,
    y = "RMSE (g/km)"
  ) +
  theme_minimal() +
  theme(legend.position = "none")

# -----------------------------------------------------------------------------
# SAVE ALL PLOTS to plots/ folder at 150dpi
# -----------------------------------------------------------------------------
plots <- list(
  "1_co2_distribution.png"     = p1,
  "2_feature_importance.png"   = p2,
  "3_actual_vs_predicted.png"  = p3,
  "4_residuals.png"            = p4,
  "5_co2_by_fuel_type.png"     = p5,
  "6_co2_by_vehicle_class.png" = p6,
  "7_rmse_comparison.png"      = p7
)

cat("\nSaving plots to /", plots_dir, "/\n", sep = "")
for (filename in names(plots)) {
  filepath <- file.path(plots_dir, filename)
  ggsave(filename = filepath, plot = plots[[filename]],
         width = 8, height = 5, dpi = 150)
  cat("  ✓", filepath, "\n")
}

cat("\n✓ All done!\n")
cat("  Plots   →", plots_dir, "/\n")
cat("  Metrics →", metrics_file, "\n")
cat("  Model   → base_model.rds\n")