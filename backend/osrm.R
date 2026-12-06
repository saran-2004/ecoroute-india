# =============================================================================
# osrm.R — EcoRoute India
# Road routing through the public OSRM server (no API key needed)
# =============================================================================

OSRM_URL <- Sys.getenv("OSRM_URL", "https://router.project-osrm.org")

# OSRM does not report road types, so estimate the road profile from the
# route's average speed: fast routes are mostly highway, slow ones city roads.
osrm_road_profile <- function(distance_km, duration_min) {
  speed <- if (duration_min > 0) distance_km / (duration_min / 60) else 55
  speed <- round(max(30, min(speed, 100)), 0)
  highway_pct <- round(max(0, min(100, (speed - 35) / (100 - 35) * 100)), 0)
  if (highway_pct >= 60) {
    road_type <- "Highway"; traffic <- "Free flow"
  } else {
    road_type <- "City";    traffic <- "Moderate"
  }
  list(
    highway_pct = highway_pct,
    city_pct    = 100 - highway_pct,
    road_type   = road_type,
    traffic     = traffic,
    speed       = speed
  )
}

# Returns a list of up to 3 driving routes (primary first), or NULL on failure.
osrm_routes <- function(origin_lng, origin_lat, dest_lng, dest_lat) {
  url <- sprintf(
    "%s/route/v1/driving/%.6f,%.6f;%.6f,%.6f?alternatives=3&overview=full&geometries=geojson",
    OSRM_URL, origin_lng, origin_lat, dest_lng, dest_lat
  )
  message("[OSRM] Requesting routes with alternatives...")

  tryCatch({
    res <- GET(url, user_agent("EcoRoute-India (Shiny app)"), timeout(20))
    if (status_code(res) != 200) {
      message(sprintf("[OSRM] Failed — HTTP %d", status_code(res)))
      return(NULL)
    }
    data <- fromJSON(rawToChar(res$content), simplifyVector = FALSE)
    if (!identical(data$code, "Ok") || length(data$routes) == 0) {
      message(sprintf("[OSRM] No route — code %s", data$code))
      return(NULL)
    }
    lapply(data$routes, function(r) {
      distance_km  <- round(r$distance / 1000, 1)
      duration_min <- round(r$duration / 60, 0)
      coords       <- r$geometry$coordinates
      coord_mat    <- do.call(rbind, lapply(coords, function(c) c(c[[1]], c[[2]])))
      profile      <- osrm_road_profile(distance_km, duration_min)
      message(sprintf("[OSRM] Route OK — %.1f km, %d min, ~%d km/h, road=%s",
                      distance_km, duration_min, profile$speed, profile$road_type))
      list(
        distance_km  = distance_km,
        duration_min = duration_min,
        polyline     = coord_mat,
        road_profile = profile,
        found        = TRUE
      )
    })
  }, error = function(e) {
    message(sprintf("[OSRM] Error — %s", e$message))
    NULL
  })
}

# Picks fastest / shortest / recommended from OSRM's alternatives.
osrm_route_set <- function(origin_lng, origin_lat, dest_lng, dest_lat) {
  alts <- osrm_routes(origin_lng, origin_lat, dest_lng, dest_lat)
  if (is.null(alts)) return(NULL)

  durations <- vapply(alts, function(a) a$duration_min, numeric(1))
  distances <- vapply(alts, function(a) a$distance_km,  numeric(1))
  fastest_i  <- which.min(durations)
  shortest_i <- which.min(distances)
  # Recommended: OSRM's primary route, unless it is already shown as fastest
  # or shortest and another alternative exists.
  others <- setdiff(seq_along(alts), c(fastest_i, shortest_i))
  recommended_i <- if (length(others) > 0) others[1] else 1

  list(
    fastest     = alts[[fastest_i]],
    shortest    = alts[[shortest_i]],
    recommended = alts[[recommended_i]]
  )
}
