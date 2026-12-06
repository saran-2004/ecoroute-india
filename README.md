# EcoRoute India — Eco-Friendly Route Optimizer

A production-quality R Shiny web application that helps users find eco-friendly
travel routes across India, track their carbon offset, and compete on a
sustainability leaderboard.

---

## How to Run

### 1. Install Required Packages

```r
install.packages(c(
  "shiny", "leaflet", "DT", "shinycssloaders",
  "randomForest", "DBI", "RSQLite", "httr", "jsonlite"
))
```

### 2. Launch the App

```r
shiny::runApp("EcoFriendlyRouteOptimizer_India")
```

Or open `app.R` in RStudio and click **Run App**.

### 3. Demo Credentials

| Username       | Password  |
|----------------|-----------|
| demo_user      | demo123   |
| delhi_commuter | pass1     |
| mumbai_green   | pass2     |
| bangalore_eco  | pass3     |

---

## Project Structure

```
EcoFriendlyRouteOptimizer_India/
├── app.R                      # Entry point: UI + Server routing
├── global.R                   # DB setup, geocoding, OSRM, ML prediction
├── ecoroute.db                # SQLite database (auto-created on first run)
├── co2_model.rds              # Trained Random Forest model
├── model_metrics.rds          # RMSE metrics for LM vs RF
├── train_co2_model.R          # Model training script
├── vehicle_emission_dataset.csv
├── modules/
│   ├── login_module.R         # Login UI & server
│   ├── signup_module.R        # Signup UI & server
│   └── dashboard_module.R     # Full dashboard: map, routes, history, leaderboard
└── www/
    ├── styles.css
    └── feature_importance.png
```

---

## What's Implemented

### SQLite Database (`ecoroute.db`)
Two tables:
- **`users`** — username, password, trees_saved. Auto-seeded with demo accounts.
- **`routes`** — full trip history per user (origin, destination, vehicle, CO₂, trees, timestamp).

The leaderboard is a live query on `users ORDER BY trees_saved DESC` — no separate table needed.

### Real Geocoding (Nominatim)
`geocode_location()` calls the Nominatim OpenStreetMap API with `countrycodes=IN`
so only Indian locations are accepted.

### Real Routing (OSRM)
`osrm_route()` calls the public OSRM demo server to get actual road distance,
duration, and a full polyline drawn on the Leaflet map.
Falls back to haversine estimation if OSRM is unreachable.

### ML Emission Prediction
Random Forest model trained on `vehicle_emission_dataset.csv` predicts base CO₂.
Vehicle-type calibration multipliers (DEFRA-informed) ensure EVs emit significantly
less than petrol/diesel vehicles. Driving style adds a final ±15% adjustment.

---

## Design

Colour palette: Sage · Terracotta · Cream · Dusty Teal · Warm Coral  
Typography: DM Serif Display (headings) + DM Sans (body)
