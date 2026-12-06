# =============================================================================

# routes.R — EcoRoute India

# Route generation — fetches from ORS, predicts CO2, selects eco route

# Depends on: ors.R, emissions.R, scoring.R

# =============================================================================

generate_routes <- function(origin_geo, dest_geo, vehicle_type, fuel_type, transmission) {
  
  olng <- origin_geo$lng; olat <- origin_geo$lat
  dlng <- dest_geo$lng;   dlat <- dest_geo$lat
  
  message(sprintf("\n[ROUTES] ── Starting route generation ──────────────────"))
  message(sprintf("[ROUTES] Vehicle:     %s %s", fuel_type, vehicle_type))
  message(sprintf("[ROUTES] Transmission: %s", transmission))
  message(sprintf("[ROUTES] Origin:      %.4f, %.4f", olat, olng))
  message(sprintf("[ROUTES] Destination: %.4f, %.4f", dlat, dlng))
  
  # -------------------------------------------------------------------------
  
  # 1. Fetch three routes: ORS if ORS_KEY is set, else OSRM (no key),
  #    else a straight-line (Haversine) estimate

  # -------------------------------------------------------------------------

  message("\n[ROUTES] Step 1 — Fetching routes")

  route_set <- NULL
  if (nchar(Sys.getenv("ORS_KEY")) > 0) {
    ors_set <- lapply(c(fastest = "fastest", shortest = "shortest",
                        recommended = "recommended"),
                      function(p) ors_route(olng, olat, dlng, dlat, preference = p))
    if (!any(vapply(ors_set, is.null, logical(1)))) route_set <- ors_set
    else message("[ROUTES] ORS failed — trying OSRM")
  }
  if (is.null(route_set)) {
    route_set <- osrm_route_set(olng, olat, dlng, dlat)
  }
  if (is.null(route_set)) {
    message("[ROUTES] OSRM failed — using Haversine fallback")
    hv <- haversine_fallback(origin_geo, dest_geo)
    route_set <- list(fastest = hv, shortest = hv, recommended = hv)
  }

  fastest_raw     <- route_set$fastest
  shortest_raw    <- route_set$shortest
  recommended_raw <- route_set$recommended
  
  # -------------------------------------------------------------------------
  
  # 2. Predict CO2 for each route using actual road profile
  
  # -------------------------------------------------------------------------
  
  message("\n[ROUTES] Step 2 — Predicting CO2 for each route")
  
  predict_for <- function(raw, label) {
    pred <- predict_emissions_ml(
      raw$distance_km,
      vehicle_type,
      fuel_type,
      traffic   = raw$road_profile$traffic,
      road_type = raw$road_profile$road_type,
      transmission = transmission   # ✅ FIXED
    )
    
    message(sprintf("[CO2] %-12s — %.1f g/km × %.1f km = %.3f kg",
                    label, pred$co2_g_per_km, raw$distance_km, pred$co2_kg))
    pred
    
  }
  
  pred_fastest     <- predict_for(fastest_raw,     "Fastest")
  pred_shortest    <- predict_for(shortest_raw,    "Shortest")
  pred_recommended <- predict_for(recommended_raw, "Recommended")
  
  # -------------------------------------------------------------------------
  
  # 3. Eco route = whichever of the 3 has lowest actual CO2
  
  # -------------------------------------------------------------------------
  
  message("\n[ROUTES] Step 3 — Selecting eco route by lowest actual CO2")
  
  raw_co2s  <- c(pred_fastest$co2_kg, pred_shortest$co2_kg, pred_recommended$co2_kg)
  best_idx  <- which.min(raw_co2s)
  best_name <- c("fastest", "shortest", "recommended")[best_idx]
  best_raw  <- list(fastest_raw, shortest_raw, recommended_raw)[[best_idx]]
  pred_eco  <- list(pred_fastest, pred_shortest, pred_recommended)[[best_idx]]
  eco_co2   <- pred_eco$co2_kg
  
  message(sprintf("[ECO] Best route: '%s' — %.3f kg CO2", best_name, eco_co2))
  
  # -------------------------------------------------------------------------
  
  # 4. Assemble route objects
  
  # -------------------------------------------------------------------------
  
  message("\n[ROUTES] Step 4 — Assembling route objects")
  
  make_route <- function(label, desc, type, raw, pred) {
    list(
      label        = label,
      desc         = desc,
      distance     = raw$distance_km,
      duration     = raw$duration_min,
      type         = type,
      polyline     = raw$polyline,
      road_type    = raw$road_profile$road_type,
      traffic      = raw$road_profile$traffic,
      co2          = pred$co2_kg,
      co2_g_per_km = pred$co2_g_per_km,
      score        = calculate_score(pred$co2_kg, eco_co2, pred$co2_g_per_km)
    )
  }
  
  routes <- list(
    make_route(
      "Fastest Route",
      sprintf("Highway-optimised (~%d km/h avg) — gets you there quickest",
              fastest_raw$road_profile$speed),
      "fastest", fastest_raw, pred_fastest
    ),
    make_route(
      "Shortest Route",
      sprintf("Minimum distance (~%d km/h avg) — least kilometres",
              shortest_raw$road_profile$speed),
      "shortest", shortest_raw, pred_shortest
    ),
    make_route(
      "Most Eco-Friendly Route",
      sprintf("Lowest emission route available (~%d km/h avg) — best choice for the environment",
              best_raw$road_profile$speed),
      "eco", best_raw, pred_eco
    )
  )
  
  # -------------------------------------------------------------------------
  
  # 5. Honest CO2 check
  
  # -------------------------------------------------------------------------
  
  message("\n[ROUTES] Step 5 — Honest CO2 check")
  
  min_other_co2 <- min(pred_fastest$co2_kg, pred_shortest$co2_kg)
  
  if (routes[[3]]$co2 == min_other_co2) {
    message(sprintf("[ECO] Eco ties with another route (%.3f kg) — same road, shown honestly",
                    routes[[3]]$co2))
  } else if (routes[[3]]$co2 < min_other_co2) {
    message(sprintf("[ECO] Eco genuinely lower — %.3f kg vs %.3f kg ✓",
                    routes[[3]]$co2, min_other_co2))
  } else {
    message(sprintf("[ECO] WARNING — eco (%.3f) > min other (%.3f) — logic error",
                    routes[[3]]$co2, min_other_co2))
  }
  
  message(sprintf(
    "[ROUTES] ── Done — F:%.3f(%+dpts)  S:%.3f(%+dpts)  E:%.3f(%+dpts) ──────\n",
    routes[[1]]$co2, routes[[1]]$score,
    routes[[2]]$co2, routes[[2]]$score,
    routes[[3]]$co2, routes[[3]]$score))
  
  routes
}
