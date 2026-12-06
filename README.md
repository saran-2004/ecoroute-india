# EcoRoute India — Eco-Friendly Route Optimizer

An R Shiny web app that helps people find greener car routes across India,
see the CO₂ each route would emit, and earn points on a sustainability
leaderboard.

---

## How to Run

### 1. Install the required packages

```r
install.packages(c(
  "shiny", "leaflet", "DT", "shinycssloaders",
  "randomForest", "DBI", "RSQLite", "httr", "jsonlite", "sodium"
))
```

### 2. Add your OpenRouteService key

Routing uses [OpenRouteService](https://openrouteservice.org/dev/#/signup)
(free key). Copy `.Renviron.example` to `.Renviron`, paste your key, and
restart R:

```
ORS_KEY=your-openrouteservice-key-here
```

`.Renviron` is git-ignored. Never paste the key into code or the R console
history. Without a key the app still runs, but distances fall back to a
straight-line estimate and no route line is drawn.

### 3. Launch the app

Open the project in RStudio and click **Run App** on `app.R`, or:

```r
shiny::runApp()
```

### 4. Demo accounts

`ecoroute.db` ships with demo users and trips. To rebuild it, delete the
file, run the app once (it creates the tables), then run
`Rscript backend/seed.R` from the project root.

| Username       | Password |
|----------------|----------|
| demo_user      | demo123  |
| delhi_commuter | pass1    |
| mumbai_green   | pass2    |
| bangalore_eco  | pass3    |
| pune_rider     | pass4    |
| chennai_metro  | pass5    |

### 5. Deploy (Posit Connect Cloud, free)

1. Make a free account at [connect.posit.cloud](https://connect.posit.cloud).
2. In R, from the project folder:
   ```r
   install.packages("rsconnect")
   rsconnect::connectCloudUser()   # sign in once in the browser
   source("deploy.R")              # publishes only the files the app needs
   ```
3. In the app's settings on Connect Cloud, add a secret variable
   `ORS_KEY` with your OpenRouteService key, then republish.

The SQLite database is copied up with the app. Accounts and trips created on
the live site may be lost when the app is republished or restarted, so treat
the hosted copy as a demo until the data moves to a hosted database.

---

## Project Structure

```
├── app.R                  # Entry point: UI + page routing (login / signup / dashboard)
├── global.R               # Loads packages, the CO2 model, and sources backend + modules
├── backend/
│   ├── config.R           # India bounds, vehicle options, vehicle → model mapping
│   ├── db.R               # SQLite schema and query helpers (sodium-hashed passwords)
│   ├── geocoding.R        # Nominatim place search, limited to India
│   ├── ors.R              # OpenRouteService routing + straight-line fallback
│   ├── emissions.R        # Random Forest CO2 prediction (g/km)
│   ├── routes.R           # Builds fastest / shortest / eco routes
│   ├── scoring.R          # Route + vehicle score (−10 to +10)
│   └── seed.R             # Demo users and trips
├── modules/
│   ├── login_module.R
│   ├── signup_module.R
│   ├── dashboard_module.R # Top bar + tabs
│   ├── tab_route.R        # Plan a trip, map, choose and save a route
│   ├── tab_history.R      # Your past trips
│   └── tab_leaderboard.R  # Everyone's total score
├── basemodel.R            # Trains the Random Forest, writes base_model.rds + plots/
├── base_model.rds         # Trained model used by the app
├── CO2_Emissions.csv      # Training data (vehicle fuel use and CO2)
├── ecoroute.db            # SQLite database
├── plots/                 # Model charts and metrics report
└── www/                   # CSS, logo, backgrounds
```

---

## How It Works

1. **Find places**: `geocode_location()` asks Nominatim (OpenStreetMap) for
   each place, limited to India.
2. **Get routes**: `ors_route()` asks OpenRouteService for the *fastest*,
   *shortest* and *recommended* routes, with road-type info used to guess
   highway vs. city driving.
3. **Predict CO₂**: a Random Forest trained on `CO2_Emissions.csv` predicts
   g/km from engine size, cylinders, fuel type, fuel use, vehicle class and
   transmission (test RMSE ≈ 4 g/km, R² ≈ 0.995; see `plots/model_metrics.txt`).
4. **Pick the eco route**: whichever of the three has the lowest predicted CO₂.
5. **Score**: up to ±5 for how close your route is to the eco route, plus up to
   ±5 for how clean your vehicle is. Saved trips add to your leaderboard total.

### Database

- **`users`**: username, hashed password, total score.
- **`routes`**: every saved trip (origin, destination, vehicle, route type,
  distance, duration, CO₂, points, time).

---

## Design

Colour palette: Sage · Terracotta · Cream · Dusty Teal · Warm Coral
Typography: DM Serif Display (headings) + DM Sans (body)
