# =============================================================================
# emissions.R — EcoRoute India
# ML-based CO2 emission prediction (FIXED)
# =============================================================================

predict_emissions_ml <- function(distance, vehicle_type, fuel_type,
                                 traffic = "Moderate", road_type = "City",
                                 transmission = "Automatic") {
  
  key <- paste0(vehicle_type, "|", fuel_type)
  mapped <- VEHICLE_MAP[[key]]
  
  if (is.null(mapped)) {
    message(sprintf("[ML] Unknown vehicle key '%s' — falling back to Sedan|Petrol", key))
    mapped <- VEHICLE_MAP[["Sedan|Petrol"]]
  }
  
  # ---------------------------------------------------------------------------
  # Fuel consumption logic
  # ---------------------------------------------------------------------------
  fuel_comb <- switch(road_type,
                      "Highway" = ifelse(mapped$fuel == "D", 7.5, 8.5),
                      "City"    = ifelse(mapped$fuel == "D", 9.5, 11.0),
                      10.0)
  
  fuel_comb <- switch(traffic,
                      "Heavy"     = fuel_comb * 1.2,
                      "Free flow" = fuel_comb * 0.9,
                      fuel_comb)
  
  # ---------------------------------------------------------------------------
  # ✅ Transmission mapping
  # ---------------------------------------------------------------------------
  trans_code <- switch(transmission,
                       "Manual"    = "M5",
                       "Automatic" = "A6",
                       "A6")
  
  # ---------------------------------------------------------------------------
  # Model input
  # ---------------------------------------------------------------------------
  new_data <- data.frame(
    Engine.Size = as.numeric(mapped$eng),
    Cylinders   = as.numeric(mapped$cyl),
    Fuel.Type   = factor(
      mapped$fuel,
      levels = co2_model$forest$xlevels$Fuel.Type
    ),
    
    Fuel.Consumption.Comb = as.numeric(fuel_comb),
    
    Vehicle.Class = factor(
      mapped$cls,
      levels = co2_model$forest$xlevels$Vehicle.Class
    ),
    
    Transmission.Type = factor(
      trans_code,
      levels = co2_model$forest$xlevels$Transmission.Type
    )
  )
  
  message(sprintf("[ML] Predicting: %s|%s road=%s traffic=%s trans=%s fuel_comb=%.1f",
                  vehicle_type, fuel_type, road_type, traffic, trans_code, fuel_comb))
  
  co2_g_per_km <- tryCatch(
    as.numeric(predict(co2_model, new_data)),
    error = function(e) {
      message(sprintf("[ML] Prediction error — %s — using fallback 180 g/km", e$message))
      180
    }
  )
  
  message(sprintf("[ML] Result — %.1f g/km → %.3f kg for %.1f km",
                  co2_g_per_km, (co2_g_per_km / 1000) * distance, distance))
  
  list(
    co2_kg       = round((co2_g_per_km / 1000) * distance, 3),
    co2_g_per_km = round(co2_g_per_km, 1)
  )
}