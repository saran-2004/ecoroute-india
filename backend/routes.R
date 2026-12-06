# =============================================================================
# routes.R - EcoRoute India
# Route generation: collects real road options, predicts CO2 for each, then
# picks the fastest, the shortest and the lowest-emission one.
# Depends on: ors.R, osrm.R, emissions.R, scoring.R
# =============================================================================

# Two routes count as the same road if distance and time are within ~1-2%.
same_route <- function(a, b) {
  abs(a$distance_km - b$distance_km) <= max(0.3, 0.01 * a$distance_km) &&
    abs(a$duration_min - b$duration_min) <= max(2, 0.02 * a$duration_min)
}

dedupe_routes <- function(routes) {
  out <- list()
  for (r in routes) {
    if (is.null(r)) next
    if (!any(vapply(out, function(o) same_route(o, r), logical(1)))) {
      out[[length(out) + 1]] <- r
    }
  }
  out
}

# All distinct road routes we can find, best source first.
collect_candidates <- function(origin_geo, dest_geo) {
  olng <- origin_geo$lng; olat <- origin_geo$lat
  dlng <- dest_geo$lng;   dlat <- dest_geo$lat
  cands <- list()

  if (nchar(Sys.getenv("ORS_KEY")) > 0) {
    for (p in c("fastest", "shortest", "recommended")) {
      cands <- c(cands, list(ors_route(olng, olat, dlng, dlat, preference = p)))
    }
  }
  cands <- c(cands, osrm_routes(olng, olat, dlng, dlat))
  cands <- dedupe_routes(cands)

  # Only one road found: look for detours, keeping ones that are not silly
  if (length(cands) == 1) {
    detours <- osrm_detour_routes(olng, olat, dlng, dlat)
    max_km  <- cands[[1]]$distance_km * 1.3
    detours <- Filter(function(r) r$distance_km <= max_km, detours)
    cands   <- dedupe_routes(c(cands, detours))
  }

  if (length(cands) == 0) {
    message("[ROUTES] No road route found - using straight-line estimate")
    cands <- list(haversine_fallback(origin_geo, dest_geo))
  }
  cands
}

generate_routes <- function(origin_geo, dest_geo, vehicle_type, fuel_type, transmission) {

  message(sprintf("\n[ROUTES] Starting route generation: %s %s (%s), %.4f,%.4f -> %.4f,%.4f",
                  fuel_type, vehicle_type, transmission,
                  origin_geo$lat, origin_geo$lng, dest_geo$lat, dest_geo$lng))

  # 1. Distinct road options
  cands <- collect_candidates(origin_geo, dest_geo)
  message(sprintf("[ROUTES] %d distinct route(s) found", length(cands)))

  # 2. Predict CO2 for each, from its distance and road profile
  preds <- lapply(cands, function(raw) {
    pred <- predict_emissions_ml(
      raw$distance_km, vehicle_type, fuel_type,
      traffic      = raw$road_profile$traffic,
      road_type    = raw$road_profile$road_type,
      transmission = transmission
    )
    message(sprintf("[CO2] %.1f km, %d min, %s -> %.1f g/km = %.3f kg",
                    raw$distance_km, raw$duration_min, raw$road_profile$road_type,
                    pred$co2_g_per_km, pred$co2_kg))
    pred
  })

  durations <- vapply(cands, function(r) r$duration_min, numeric(1))
  distances <- vapply(cands, function(r) r$distance_km,  numeric(1))
  co2s      <- vapply(preds, function(p) p$co2_kg,       numeric(1))

  # 3. Who wins what (ties broken by lower CO2)
  roles <- c(
    fastest  = order(durations, co2s)[1],
    shortest = order(distances, co2s)[1],
    eco      = order(co2s, durations)[1]
  )
  eco_co2 <- co2s[roles[["eco"]]]

  role_names <- c(fastest = "Fastest", shortest = "Shortest", eco = "Most Eco-Friendly")

  # 4. One card per distinct winning route
  routes <- list()
  for (idx in unique(roles)) {
    my_roles <- names(roles)[roles == idx]
    raw  <- cands[[idx]]
    pred <- preds[[idx]]
    type <- if ("eco" %in% my_roles) "eco" else my_roles[1]
    spd  <- raw$road_profile$speed

    if (length(cands) == 1) {
      label <- "Only Route Found"
      desc  <- if (is.null(raw$polyline)) {
        "Road routing is unavailable right now, so this is a straight-line estimate"
      } else {
        sprintf("Only one sensible road links these places (~%d km/h avg), so it is the fastest, shortest and greenest option", spd)
      }
    } else if (length(my_roles) == 3) {
      label <- "Best Route (Fastest, Shortest & Greenest)"
      desc  <- sprintf("Beats the other %d road option(s) on time, distance and CO\U{2082} (~%d km/h avg)",
                       length(cands) - 1, spd)
    } else {
      label <- paste(paste(role_names[my_roles], collapse = " & "), "Route")
      desc  <- switch(type,
        eco      = sprintf("Lowest CO\U{2082} of the %d routes found (~%d km/h avg) \U{2014} best for the environment",
                           length(cands), spd),
        fastest  = sprintf("Quickest road (~%d km/h avg) \U{2014} gets you there soonest", spd),
        shortest = sprintf("Fewest kilometres (~%d km/h avg)", spd)
      )
    }

    routes[[length(routes) + 1]] <- list(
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

  # Fill up to three cards with the other roads found, so there is a real
  # choice even when one road wins on everything
  others <- setdiff(seq_along(cands), unique(roles))
  others <- others[order(co2s[others])]
  best_min <- durations[roles[["fastest"]]]
  for (k in seq_len(min(length(others), 3 - length(routes)))) {
    idx  <- others[k]
    raw  <- cands[[idx]]
    pred <- preds[[idx]]
    routes[[length(routes) + 1]] <- list(
      label        = "Alternative Route",
      desc         = sprintf("A different road (~%d km/h avg): %+d min and %+.1f kg CO\U{2082} compared with the best option",
                             raw$road_profile$speed,
                             as.integer(raw$duration_min - best_min),
                             pred$co2_kg - eco_co2),
      distance     = raw$distance_km,
      duration     = raw$duration_min,
      type         = paste0("alt", k),
      polyline     = raw$polyline,
      road_type    = raw$road_profile$road_type,
      traffic      = raw$road_profile$traffic,
      co2          = pred$co2_kg,
      co2_g_per_km = pred$co2_g_per_km,
      score        = calculate_score(pred$co2_kg, eco_co2, pred$co2_g_per_km)
    )
  }

  # Eco card last, like before
  types  <- vapply(routes, function(r) r$type, character(1))
  routes <- routes[order(match(types, c("fastest", "shortest", "alt1", "alt2", "eco")))]

  message(sprintf("[ROUTES] Done - %s", paste(vapply(routes, function(r)
    sprintf("%s %.1fkm %.3fkg %+dpts", r$type, r$distance, r$co2, r$score), character(1)),
    collapse = " | ")))
  routes
}
