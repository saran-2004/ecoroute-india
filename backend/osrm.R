# =============================================================================
# osrm.R - EcoRoute India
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

# Asks OSRM for a driving route through the given points (a list of
# c(lng, lat)). Returns a list of routes (primary first), or NULL on failure.
osrm_request <- function(points, alternatives = TRUE) {
  coords <- paste(vapply(points, function(p) sprintf("%.6f,%.6f", p[1], p[2]),
                         character(1)), collapse = ";")
  url <- sprintf(
    "%s/route/v1/driving/%s?alternatives=%s&overview=full&geometries=geojson",
    OSRM_URL, coords, if (alternatives) "3" else "false"
  )
  tryCatch({
    res <- GET(url, user_agent("EcoRoute-India (Shiny app)"), timeout(20))
    if (status_code(res) != 200) {
      message(sprintf("[OSRM] Failed - HTTP %d", status_code(res)))
      return(NULL)
    }
    data <- fromJSON(rawToChar(res$content), simplifyVector = FALSE)
    if (!identical(data$code, "Ok") || length(data$routes) == 0) {
      message(sprintf("[OSRM] No route - code %s", data$code))
      return(NULL)
    }
    lapply(data$routes, function(r) {
      distance_km  <- round(r$distance / 1000, 1)
      duration_min <- round(r$duration / 60, 0)
      coords       <- r$geometry$coordinates
      coord_mat    <- do.call(rbind, lapply(coords, function(c) c(c[[1]], c[[2]])))
      profile      <- osrm_road_profile(distance_km, duration_min)
      message(sprintf("[OSRM] Route OK - %.1f km, %d min, ~%d km/h, road=%s",
                      distance_km, duration_min, profile$speed, profile$road_type))
      list(
        distance_km  = distance_km,
        duration_min = duration_min,
        polyline     = coord_mat,
        road_profile = profile,
        source       = "OSRM",
        found        = TRUE
      )
    })
  }, error = function(e) {
    message(sprintf("[OSRM] Error - %s", e$message))
    NULL
  })
}

# OSRM's own alternatives between two points.
osrm_routes <- function(origin_lng, origin_lat, dest_lng, dest_lat) {
  message("[OSRM] Requesting routes with alternatives...")
  osrm_request(list(c(origin_lng, origin_lat), c(dest_lng, dest_lat)))
}

# When OSRM finds only one road, look for other roads by routing through a
# point pushed sideways from the midpoint, once on each side.
osrm_detour_routes <- function(origin_lng, origin_lat, dest_lng, dest_lat,
                               offset = 0.12) {
  mid_lng <- (origin_lng + dest_lng) / 2
  mid_lat <- (origin_lat + dest_lat) / 2
  # perpendicular to the straight line, scaled to the trip length
  perp <- c(-(dest_lat - origin_lat), dest_lng - origin_lng) * offset
  out <- list()
  for (side in c(1, -1)) {
    via <- c(mid_lng + side * perp[1], mid_lat + side * perp[2])
    message(sprintf("[OSRM] Trying a detour via %.4f, %.4f", via[2], via[1]))
    Sys.sleep(1)  # the public server allows about one request per second
    r <- osrm_request(list(c(origin_lng, origin_lat), via, c(dest_lng, dest_lat)),
                      alternatives = FALSE)
    if (!is.null(r)) out <- c(out, r[1])
  }
  out
}
