# =============================================================================
# seed.R — EcoRoute India
# Run ONCE to populate the database with demo users and sample routes.
# Safe to re-run — exits early if users already exist.
#
# Usage:
#   Rscript seed.R
#   — or from within a running R session —
#   source("seed.R")
# =============================================================================

library(DBI)
library(RSQLite)
library(sodium)

db_path <- "ecoroute.db"
con     <- dbConnect(RSQLite::SQLite(), db_path)

# Guard: don't seed if users already exist
existing <- dbGetQuery(con, "SELECT COUNT(*) AS n FROM users")$n
if (existing > 0) {
  message(sprintf("[SEED] Database already has %d users — skipping seed.", existing))
  dbDisconnect(con)
  quit(save = "no")
}

message("[SEED] Seeding users...")

# -----------------------------------------------------------------------------
# USERS
# -----------------------------------------------------------------------------
seed_users <- list(
  list(username = "demo_user",      password = "demo123"),
  list(username = "delhi_commuter", password = "pass1"),
  list(username = "mumbai_green",   password = "pass2"),
  list(username = "bangalore_eco",  password = "pass3"),
  list(username = "pune_rider",     password = "pass4"),
  list(username = "chennai_metro",  password = "pass5")
)

for (u in seed_users) {
  dbExecute(con,
            "INSERT INTO users (username, password, score) VALUES (?, ?, 0)",
            params = list(u$username, password_store(u$password))
  )
  message(sprintf("[SEED] User inserted: %s", u$username))
}

# -----------------------------------------------------------------------------
# ROUTES
# -----------------------------------------------------------------------------
message("[SEED] Seeding routes...")

seed_routes <- data.frame(
  username = c(
    "bangalore_eco", "bangalore_eco", "bangalore_eco",
    "bangalore_eco", "bangalore_eco", "bangalore_eco",
    "delhi_commuter", "delhi_commuter", "delhi_commuter",
    "delhi_commuter", "delhi_commuter",
    "mumbai_green",  "mumbai_green",  "mumbai_green",
    "mumbai_green",
    "chennai_metro", "chennai_metro", "chennai_metro",
    "pune_rider",    "pune_rider",    "pune_rider",
    "demo_user",     "demo_user",     "demo_user"
  ),
  origin = c(
    "Koramangala, Bangalore", "Whitefield, Bangalore",  "Indiranagar, Bangalore",
    "MG Road, Bangalore",     "HSR Layout, Bangalore",  "Marathahalli, Bangalore",
    "Connaught Place, Delhi", "Lajpat Nagar, Delhi",    "Dwarka, Delhi",
    "Karol Bagh, Delhi",      "Saket, Delhi",
    "Bandra, Mumbai",         "Andheri, Mumbai",        "Dadar, Mumbai",
    "Colaba, Mumbai",
    "T Nagar, Chennai",       "Anna Nagar, Chennai",    "Adyar, Chennai",
    "Shivajinagar, Pune",     "Kothrud, Pune",          "Hinjewadi, Pune",
    "Connaught Place, Delhi", "Bandra, Mumbai",         "Gurugram, Haryana"
  ),
  destination = c(
    "Electronic City, Bangalore", "MG Road, Bangalore",           "Hebbal, Bangalore",
    "Jayanagar, Bangalore",       "Kempegowda Airport, Bangalore", "Koramangala, Bangalore",
    "Gurugram, Haryana",          "Noida Sector 18",               "Chandni Chowk, Delhi",
    "IGI Airport, Delhi",         "Vasant Kunj, Delhi",
    "Thane, Maharashtra",         "Juhu, Mumbai",                  "Powai, Mumbai",
    "Bandra, Mumbai",
    "Guindy, Chennai",            "Velachery, Chennai",            "Chennai Central",
    "Pimpri, Pune",               "Viman Nagar, Pune",             "Magarpatta, Pune",
    "Lajpat Nagar, Delhi",        "Andheri, Mumbai",               "Connaught Place, Delhi"
  ),
  vehicle_type = c(
    "Hatchback", "Hatchback", "Sedan",
    "Sedan",     "Hatchback", "Hatchback",
    "Sedan",     "Sedan",     "Hatchback",
    "Sedan",     "Hatchback",
    "SUV",       "Sedan",     "Hatchback",
    "Sedan",
    "Hatchback", "Sedan",     "Hatchback",
    "SUV",       "Sedan",     "Hatchback",
    "SUV",       "Sedan",     "MUV"
  ),
  fuel_type = c(
    "Hybrid",  "Hybrid",  "Hybrid",
    "Petrol",  "Hybrid",  "Petrol",
    "Hybrid",  "Hybrid",  "Petrol",
    "Hybrid",  "Petrol",
    "Hybrid",  "Petrol",  "Hybrid",
    "Petrol",
    "Hybrid",  "Petrol",  "Hybrid",
    "Diesel",  "Petrol",  "Hybrid",
    "Diesel",  "Petrol",  "Diesel"
  ),
  route_type = c(
    "Most Eco-Friendly Route", "Most Eco-Friendly Route", "Most Eco-Friendly Route",
    "Most Eco-Friendly Route", "Most Eco-Friendly Route", "Shortest Route",
    "Most Eco-Friendly Route", "Most Eco-Friendly Route", "Most Eco-Friendly Route",
    "Shortest Route",          "Fastest Route",
    "Most Eco-Friendly Route", "Most Eco-Friendly Route", "Shortest Route",
    "Fastest Route",
    "Most Eco-Friendly Route", "Shortest Route",          "Fastest Route",
    "Most Eco-Friendly Route", "Shortest Route",          "Fastest Route",
    "Most Eco-Friendly Route", "Shortest Route",          "Fastest Route"
  ),
  distance_km = c(
    22.8, 20.4, 17.6, 12.9, 40.2, 15.3,
    28.4, 14.2, 18.7, 23.1, 11.5,
    32.6,  9.8, 24.3, 10.1,
    11.4, 14.8, 18.3,
    9.3, 13.7, 16.2,
    18.5, 12.3, 30.0
  ),
  duration_min = c(
    40, 38, 32, 25, 65, 28,
    52, 28, 41, 38, 22,
    55, 18, 44, 19,
    22, 30, 35,
    20, 28, 31,
    35, 24, 42
  ),
  co2_kg = c(
    0.612, 0.547, 0.823, 0.601, 1.079, 0.714,
    0.763, 0.382, 0.869, 1.072, 0.534,
    1.820, 0.456, 1.130, 0.471,
    0.307, 0.688, 0.850,
    0.992, 1.415, 0.754,
    1.990, 1.140, 3.210
  ),
  score = c(
    7L,  8L,  6L,  5L,  7L,  3L,
    6L,  8L,  5L,  3L, -1L,
    3L,  4L,  2L, -2L,
    8L,  3L, -1L,
    3L,  1L,  4L,
    2L,  1L, -3L
  ),
  timestamp = c(
    "2025-02-28 08:14:02", "2025-02-27 17:52:11", "2025-02-25 09:05:44",
    "2025-02-22 06:30:19", "2025-02-20 18:41:33", "2025-02-18 08:10:00",
    "2025-02-28 07:48:15", "2025-02-27 09:12:34", "2025-02-25 17:30:09",
    "2025-02-23 08:05:52", "2025-02-21 07:58:41",
    "2025-02-28 09:22:05", "2025-02-26 13:10:48", "2025-02-24 08:55:21",
    "2025-02-21 19:03:57",
    "2025-02-28 07:55:30", "2025-02-26 08:40:22", "2025-02-23 17:12:47",
    "2025-02-28 08:02:41", "2025-02-26 07:45:18", "2025-02-24 17:58:03",
    "2025-02-20 10:30:00", "2025-02-15 14:20:00", "2025-02-10 09:05:00"
  ),
  stringsAsFactors = FALSE
)

dbWriteTable(con, "routes", seed_routes, append = TRUE, row.names = FALSE)
message("[SEED] Routes inserted")

# -----------------------------------------------------------------------------
# BACKFILL USER SCORES FROM ROUTES
# -----------------------------------------------------------------------------
dbExecute(con, "
  UPDATE users
  SET score = (
    SELECT COALESCE(SUM(score), 0)
    FROM routes
    WHERE routes.username = users.username
  )
")
message("[SEED] User scores updated from routes")

dbDisconnect(con)
message("[SEED] Done ✓")