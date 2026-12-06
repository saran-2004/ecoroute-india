# =============================================================================
# geocoding.R — EcoRoute India
# Nominatim geocoding (India only)
# =============================================================================

geocode_location <- function(place_text) {
  message(sprintf("[GEO] Geocoding: '%s'", place_text))
  tryCatch({
    res <- GET(
      "https://nominatim.openstreetmap.org/search",
      query = list(
        q            = paste0(place_text, ", India"),
        format       = "json",
        countrycodes = "IN",
        limit        = 1
      ),
      add_headers(`User-Agent` = "EcoRouteIndia/1.0 (shiny-app)")
    )
    if (status_code(res) != 200) {
      message(sprintf("[GEO] Failed — HTTP %d", status_code(res)))
      return(list(found = FALSE))
    }
    results <- content(res, as = "parsed")
    if (length(results) == 0) {
      message("[GEO] No results found")
      return(list(found = FALSE))
    }
    r   <- results[[1]]
    lat <- as.numeric(r$lat)
    lng <- as.numeric(r$lon)
    if (lat < INDIA_LAT_MIN || lat > INDIA_LAT_MAX ||
        lng < INDIA_LNG_MIN || lng > INDIA_LNG_MAX) {
      message(sprintf("[GEO] Result outside India bounds (%.4f, %.4f)", lat, lng))
      return(list(found = FALSE))
    }
    message(sprintf("[GEO] Found: %.4f, %.4f — %s", lat, lng, r$display_name))
    list(lat = lat, lng = lng, found = TRUE, display_name = r$display_name)
  }, error = function(e) {
    message(sprintf("[GEO] Error — %s", e$message))
    list(found = FALSE)
  })
}