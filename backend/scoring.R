# =============================================================================
# scoring.R — EcoRoute India
# CO2 scoring logic
# =============================================================================

# -----------------------------------------------------------------------------
# SCORING
# Two components, total range -10 to +10
#
# ROUTE component (-5 to +5):
#   How much extra CO2 did you emit vs the eco route on this trip?
#     0%  excess → +5
#     2%  excess → 5 - (0.02*50) = +4  
#     5%  excess → 5 - (0.05*50) = +3  
#     10% excess → 5 - (0.10*50) =  0  
#     20% excess → 5 - (0.20*50) = -5 
#
# VEHICLE component (-5 to +5):
#   How clean is your vehicle vs worst case (Diesel MUV = 268 g/km)?
#   ~148 g/km (Hybrid Hatchback) → +5
#   ~185 g/km (Petrol Sedan)     → +2
#   ~218 g/km (Diesel Hatchback) →  0
#   ~245 g/km (Diesel SUV)       → -2
#   ~268 g/km (Diesel MUV heavy) → -5
# -----------------------------------------------------------------------------
WORST_CASE_CO2_G_PER_KM <- 268

calculate_vehicle_score <- function(co2_g_per_km) {
  norm  <- 1 - min(co2_g_per_km, WORST_CASE_CO2_G_PER_KM) / WORST_CASE_CO2_G_PER_KM
  score <- round((norm * 10) - 5)
  as.integer(max(-5L, min(5L, score)))
}

calculate_route_score <- function(route_co2_kg, eco_co2_kg) {
  if (eco_co2_kg == 0) return(0L)
  excess_frac <- (route_co2_kg - eco_co2_kg) / eco_co2_kg
  # Increase multiplier from 20 to 50 — more sensitive to small differences
  # 0%  excess → +5
  # 2%  excess → 5 - (0.02*50) = +4  
  # 5%  excess → 5 - (0.05*50) = +3  
  # 10% excess → 5 - (0.10*50) =  0  
  # 20% excess → 5 - (0.20*50) = -5  
  score <- round(5 - (excess_frac * 50))
  as.integer(max(-5L, min(5L, score)))
}

calculate_score <- function(route_co2_kg, eco_co2_kg, co2_g_per_km) {
  r <- calculate_route_score(route_co2_kg, eco_co2_kg)
  v <- calculate_vehicle_score(co2_g_per_km)
  total <- as.integer(max(-10L, min(10L, r + v)))
  message(sprintf("[SCORE] route=%+d  vehicle=%+d  total=%+d  (excess=%.1f%%)",
                  r, v, total,
                  ((route_co2_kg - eco_co2_kg) / max(eco_co2_kg, 0.001)) * 100))
  total
}