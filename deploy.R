# =============================================================================
# deploy.R — publish EcoRoute India to Posit Connect Cloud (free plan)
#
# One-time setup (run in the R console, from the project folder):
#   install.packages("rsconnect")
#   rsconnect::connectCloudUser()   # opens the browser to sign in / authorize
#
# Then each time you want to publish:
#   source("deploy.R")
#
# After the first publish, open the app's Settings in Connect Cloud and add a
# secret variable named ORS_KEY with your OpenRouteService key, then republish
# (or restart) so the app picks it up.
# =============================================================================

# Only the files the running app needs. Training data, the training script,
# plots and R session files (.Rhistory, .RData, .Renviron) stay off the server.
app_files <- c(
  "app.R", "global.R",
  list.files("backend", full.names = TRUE, pattern = "\\.R$"),
  list.files("modules", full.names = TRUE, pattern = "\\.R$"),
  list.files("www", full.names = TRUE),
  "base_model.rds", "ecoroute.db"
)
app_files <- setdiff(app_files, "backend/seed.R")

rsconnect::deployApp(
  appDir         = ".",
  appFiles       = app_files,
  appPrimaryDoc  = "app.R",
  appTitle       = "EcoRoute India",
  launch.browser = TRUE
)
