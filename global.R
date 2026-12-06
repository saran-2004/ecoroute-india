# =============================================================================
# global.R — EcoRoute India
# Loads libraries, ML model, then sources modular files
# =============================================================================

library(shiny)
library(leaflet)
library(DT)
library(shinycssloaders)
library(randomForest)
library(DBI)
library(RSQLite)
library(httr)
library(jsonlite)
library(sodium)

# -----------------------------------------------------------------------------
# LOAD TRAINED ML MODEL
# -----------------------------------------------------------------------------
message("[INIT] Loading CO2 model...")
co2_model <- readRDS("base_model.rds")
message("[INIT] CO2 model loaded OK")

# -----------------------------------------------------------------------------
# SOURCE MODULES
# (order matters — later files depend on earlier ones)
# Non-ASCII text in code is written as \U{...} escapes so it shows correctly
# on servers whose locale is not UTF-8 (it showed up as <e2><80><94> on
# Connect Cloud); comments can stay as plain text.
# -----------------------------------------------------------------------------
source("backend/config.R")     # constants, VEHICLE_MAP, VEHICLE_CLASS_LEVELS
source("backend/scoring.R")    # calculate_score and helpers        (needs: config)
source("backend/db.R")         # init_db(), get_con(), db_* helpers (needs: -)
source("backend/geocoding.R")  # geocode_location()                 (needs: config)
source("backend/ors.R")        # ors_route(), haversine_fallback()  (needs: -)
source("backend/osrm.R")       # osrm_routes()                      (needs: -)
source("backend/emissions.R")  # predict_emissions_ml()             (needs: config, co2_model)
source("backend/routes.R")     # generate_routes()                  (needs: ors, emissions, scoring)

# -----------------------------------------------------------------------------
# SOURCE UI MODULES
# (tab files must come before dashboard_module)
# -----------------------------------------------------------------------------
source("modules/tab_route.R")        # tabRouteUI()       + tabRouteServer()
source("modules/tab_history.R")      # tabHistoryUI()     + tabHistoryServer()
source("modules/tab_leaderboard.R")  # tabLeaderboardUI() + tabLeaderboardServer()
source("modules/dashboard_module.R") # dashboardUI()      + dashboardServer()

message("[INIT] global.R loaded successfully \U{2713}")
