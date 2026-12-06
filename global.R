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
# encoding = "UTF-8" keeps dashes and symbols intact on Linux servers whose
# locale is not UTF-8 (they showed up as <e2><80><94> on Connect Cloud)
# -----------------------------------------------------------------------------
source(encoding = "UTF-8", "backend/config.R")     # constants, VEHICLE_MAP, VEHICLE_CLASS_LEVELS
source(encoding = "UTF-8", "backend/scoring.R")    # calculate_score and helpers        (needs: config)
source(encoding = "UTF-8", "backend/db.R")         # init_db(), get_con(), db_* helpers (needs: —)
source(encoding = "UTF-8", "backend/geocoding.R")  # geocode_location()                 (needs: config)
source(encoding = "UTF-8", "backend/ors.R")        # ors_route(), haversine_fallback()  (needs: —)
source(encoding = "UTF-8", "backend/osrm.R")       # osrm_route_set()                   (needs: —)
source(encoding = "UTF-8", "backend/emissions.R")  # predict_emissions_ml()             (needs: config, co2_model)
source(encoding = "UTF-8", "backend/routes.R")     # generate_routes()                  (needs: ors, emissions, scoring)

# -----------------------------------------------------------------------------
# SOURCE UI MODULES
# (tab files must come before dashboard_module)
# -----------------------------------------------------------------------------
source(encoding = "UTF-8", "modules/tab_route.R")        # tabRouteUI()       + tabRouteServer()
source(encoding = "UTF-8", "modules/tab_history.R")      # tabHistoryUI()     + tabHistoryServer()
source(encoding = "UTF-8", "modules/tab_leaderboard.R")  # tabLeaderboardUI() + tabLeaderboardServer()
source(encoding = "UTF-8", "modules/dashboard_module.R") # dashboardUI()      + dashboardServer()

message("[INIT] global.R loaded successfully ✓")