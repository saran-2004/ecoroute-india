# =============================================================================
# config.R — EcoRoute India
# Constants, vehicle options, and vehicle class levels
# =============================================================================

# -----------------------------------------------------------------------------
# INDIA MAP BOUNDS
# -----------------------------------------------------------------------------
INDIA_LAT_MIN <- 6
INDIA_LAT_MAX <- 37
INDIA_LNG_MIN <- 68
INDIA_LNG_MAX <- 97
INDIA_CENTER  <- c(22.5937, 78.9629)
INDIA_ZOOM    <- 5
MAX_ROUTE_KM  <- 3500

# -----------------------------------------------------------------------------
# VEHICLE OPTIONS
# -----------------------------------------------------------------------------
VEHICLE_TYPES <- c("Hatchback", "Sedan", "SUV", "MUV")
FUEL_TYPES    <- c("Petrol", "Diesel", "Hybrid")

VEHICLE_MAP <- list(
  "Hatchback|Petrol" = list(eng = 1.2, cyl = 3, fuel = "X", cls = "SUBCOMPACT"),
  "Hatchback|Diesel" = list(eng = 1.5, cyl = 4, fuel = "D", cls = "SUBCOMPACT"),
  "Hatchback|Hybrid" = list(eng = 1.5, cyl = 4, fuel = "X", cls = "COMPACT"),
  "Sedan|Petrol"     = list(eng = 2.0, cyl = 4, fuel = "X", cls = "MID-SIZE"),
  "Sedan|Diesel"     = list(eng = 2.0, cyl = 4, fuel = "D", cls = "MID-SIZE"),
  "Sedan|Hybrid"     = list(eng = 1.8, cyl = 4, fuel = "X", cls = "COMPACT"),
  "SUV|Petrol"       = list(eng = 2.5, cyl = 6, fuel = "X", cls = "SUV - SMALL"),
  "SUV|Diesel"       = list(eng = 2.5, cyl = 6, fuel = "D", cls = "SUV - STANDARD"),
  "SUV|Hybrid"       = list(eng = 2.0, cyl = 4, fuel = "X", cls = "SUV - SMALL"),
  "MUV|Petrol"       = list(eng = 2.5, cyl = 6, fuel = "X", cls = "MINIVAN"),
  "MUV|Diesel"       = list(eng = 2.5, cyl = 6, fuel = "D", cls = "MINIVAN"),
  "MUV|Hybrid"       = list(eng = 2.0, cyl = 4, fuel = "X", cls = "MINIVAN")
)

VEHICLE_CLASS_LEVELS <- c(
  "COMPACT", "FULL-SIZE", "MID-SIZE",
  "MINICOMPACT", "MINIVAN",
  "PICKUP TRUCK - SMALL", "PICKUP TRUCK - STANDARD",
  "SPECIAL PURPOSE VEHICLE",
  "STATION WAGON - MID-SIZE", "STATION WAGON - SMALL",
  "SUBCOMPACT", "SUV - SMALL", "SUV - STANDARD",
  "TWO-SEATER", "VAN - CARGO", "VAN - PASSENGER"
)