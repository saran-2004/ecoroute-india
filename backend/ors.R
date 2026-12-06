# =============================================================================
# ors.R — EcoRoute India
# OpenRouteService API, waytype parsing, Haversine fallback
# =============================================================================

# -----------------------------------------------------------------------------
# PARSE WAYTYPE EXTRAS
# -----------------------------------------------------------------------------
parse_waytype <- function(extras) {
  default <- list(
    highway_pct = 50,
    city_pct    = 50,
    road_type   = "City",
    traffic     = "Moderate",
    speed       = 55
  )
  if (is.null(extras) || is.null(extras$waytypes)) return(default)
  summary_list <- extras$waytypes$summary
  if (is.null(summary_list) || length(summary_list) == 0) return(default)
  
  pct_by_type <- list()
  for (s in summary_list) {
    pct_by_type[[as.character(s$value)]] <- s$amount
  }
  get_pct <- function(ids) {
    total <- 0
    for (id in as.character(ids)) {
      if (!is.null(pct_by_type[[id]])) total <- total + pct_by_type[[id]]
    }
    total
  }
  highway_pct <- get_pct(c(10, 1))
  city_pct    <- get_pct(c(2, 3))
  avg_speed   <- round((highway_pct * 100 + city_pct * 35) / 100, 0)
  avg_speed   <- max(30, min(avg_speed, 100))
  
  if (highway_pct >= 60) {
    road_type <- "Highway"
    traffic   <- "Free flow"
  } else {
    road_type <- "City"
    traffic   <- "Moderate"
  }
  list(
    highway_pct = highway_pct,
    city_pct    = city_pct,
    road_type   = road_type,
    traffic     = traffic,
    speed       = avg_speed
  )
}

# -----------------------------------------------------------------------------
# OPENROUTESERVICE ROUTING
# -----------------------------------------------------------------------------
ors_route <- function(origin_lng, origin_lat, dest_lng, dest_lat,
                      preference = "fastest") {
  key <- Sys.getenv("ORS_KEY")
  if (nchar(key) == 0) {
    message("[ORS] No API key found — falling back to Haversine")
    return(NULL)
  }
  
  message(sprintf("[ORS] Requesting '%s' route...", preference))
  
  url  <- "https://api.openrouteservice.org/v2/directions/driving-car/geojson"
  body <- list(
    coordinates = list(c(origin_lng, origin_lat), c(dest_lng, dest_lat)),
    preference  = preference,
    units       = "km",
    extra_info  = list("waytype")
  )
  
  tryCatch({
    res <- POST(
      url,
      add_headers(Authorization = key, `Content-Type` = "application/json"),
      body    = toJSON(body, auto_unbox = TRUE),
      timeout(15)
    )
    if (status_code(res) != 200) {
      message(sprintf("[ORS] '%s' failed — HTTP %d", preference, status_code(res)))
      return(NULL)
    }
    data     <- fromJSON(rawToChar(res$content), simplifyVector = FALSE)
    features <- data$features
    if (is.null(features) || length(features) == 0) {
      message(sprintf("[ORS] '%s' returned no features", preference))
      return(NULL)
    }
    feat         <- features[[1]]
    summary      <- feat$properties$summary
    distance_km  <- summary$distance
    duration_s   <- summary$duration
    coords       <- feat$geometry$coordinates
    coord_mat    <- do.call(rbind, lapply(coords, function(c) c(c[[1]], c[[2]])))
    road_profile <- parse_waytype(feat$properties$extras)
    
    message(sprintf("[ORS] '%s' OK — %.1f km, %d min, road=%s, traffic=%s",
                    preference,
                    round(distance_km, 1),
                    round(duration_s / 60, 0),
                    road_profile$road_type,
                    road_profile$traffic))
    
    list(
      distance_km  = round(distance_km, 1),
      duration_min = round(duration_s / 60, 0),
      polyline     = coord_mat,
      road_profile = road_profile,
      found        = TRUE
    )
  }, error = function(e) {
    message(sprintf("[ORS] '%s' error — %s", preference, e$message))
    NULL
  })
}

# -----------------------------------------------------------------------------
# HAVERSINE FALLBACK
# -----------------------------------------------------------------------------
haversine_fallback <- function(origin_geo, dest_geo) {
  message("[HAVERSINE] Calculating straight-line fallback distance...")
  R    <- 6371
  dlat <- (dest_geo$lat - origin_geo$lat) * pi / 180
  dlng <- (dest_geo$lng - origin_geo$lng) * pi / 180
  a    <- sin(dlat/2)^2 + cos(origin_geo$lat*pi/180) *
    cos(dest_geo$lat*pi/180) * sin(dlng/2)^2
  dist <- round(R * 2 * atan2(sqrt(a), sqrt(1-a)) * 1.35, 1)
  dur  <- round(dist / 55 * 60, 0)
  message(sprintf("[HAVERSINE] Fallback: %.1f km, %d min", dist, dur))
  list(
    distance_km  = dist,
    duration_min = dur,
    polyline     = NULL,
    road_profile = list(
      highway_pct = 50, city_pct = 50,
      road_type = "City", traffic = "Moderate", speed = 55
    ),
    found = TRUE
  )
}