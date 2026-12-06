# =============================================================================
# modules/tab_route.R — Current Route Tab (WITH TRANSMISSION)
# =============================================================================

# -----------------------------------------------------------------------------
# UI
# -----------------------------------------------------------------------------
tabRouteUI <- function(ns) {
  tabPanel("Current Route",
           div(class = "tab-content-wrapper",
               div(class = "route-layout",
                   
                   # Left: inputs
                   div(class = "route-inputs-panel",
                       div(class = "panel-card",
                           h3(class = "panel-title", "Plan Your Trip"),
                           
                           div(class = "form-group",
                               tags$label("Origin"),
                               textInput(ns("origin"), label = NULL,
                                         placeholder = "e.g. Connaught Place, Delhi")
                           ),
                           div(class = "form-group",
                               tags$label("Destination"),
                               textInput(ns("destination"), label = NULL,
                                         placeholder = "e.g. Bandra, Mumbai")
                           ),
                           div(class = "form-group",
                               tags$label("Vehicle Type"),
                               selectInput(ns("vehicle_type"), label = NULL, choices = VEHICLE_TYPES)
                           ),
                           div(class = "form-group",
                               tags$label("Fuel Type"),
                               selectInput(ns("fuel_type"), label = NULL, choices = FUEL_TYPES)
                           ),
                           
                           # ✅ Transmission added
                           div(class = "form-group",
                               tags$label("Transmission"),
                               selectInput(ns("transmission"), label = NULL,
                                           choices = c("Automatic", "Manual"),
                                           selected = "Automatic")
                           ),
                           
                           actionButton(ns("find_route_btn"), "Find Eco Routes",
                                        class = "btn-primary-eco btn-full"),
                           div(class = "map-hint",
                               p("Enter Indian cities or landmarks. Routes are calculated
            using real road distances.")
                           )
                       )
                   ),
                   
                   # Right: map + route cards
                   div(class = "route-map-panel",
                       div(class = "panel-card map-card",
                           withSpinner(
                             leafletOutput(ns("india_map"), height = "420px"),
                             color = "#2D5A30"
                           )
                       ),
                       uiOutput(ns("route_results_ui")),
                       uiOutput(ns("action_bar_ui"))
                   )
               )
           )
           
  )
}

# -----------------------------------------------------------------------------
# SERVER
# -----------------------------------------------------------------------------
tabRouteServer <- function(input, output, session, session_state) {
  
  route_data     <- reactiveVal(NULL)
  origin_geo     <- reactiveVal(NULL)
  dest_geo       <- reactiveVal(NULL)
  selected_route <- reactiveVal(NULL)
  
  # Base map
  output$india_map <- renderLeaflet({
    leaflet() %>%
      addProviderTiles(providers$CartoDB.Positron) %>%
      setView(lng = INDIA_CENTER[2], lat = INDIA_CENTER[1], zoom = INDIA_ZOOM) %>%
      setMaxBounds(
        lng1 = INDIA_LNG_MIN, lat1 = INDIA_LAT_MIN,
        lng2 = INDIA_LNG_MAX, lat2 = INDIA_LAT_MAX
      )
  })
  
  # Find Routes
  observeEvent(input$find_route_btn, {
    req(nchar(trimws(input$origin)) > 0,
        nchar(trimws(input$destination)) > 0)
    
    route_data(NULL)
    selected_route(NULL)
    
    withProgress(message = "Finding eco routes...", value = 0, {
      
      incProgress(0.2, detail = "Geocoding origin...")
      og <- geocode_location(trimws(input$origin))
      if (!og$found) {
        showNotification(
          "Could not find origin. Try a city name like 'Mumbai' or 'Delhi'.",
          type = "error", duration = 5)
        return()
      }
      origin_geo(og)
      
      incProgress(0.2, detail = "Geocoding destination...")
      dg <- geocode_location(trimws(input$destination))
      if (!dg$found) {
        showNotification(
          "Could not find destination. Try a city name like 'Bangalore' or 'Chennai'.",
          type = "error", duration = 5)
        return()
      }
      dest_geo(dg)
      
      # Distance check
      R    <- 6371
      dlat <- (dg$lat - og$lat) * pi / 180
      dlng <- (dg$lng - og$lng) * pi / 180
      a    <- sin(dlat/2)^2 + cos(og$lat*pi/180)*cos(dg$lat*pi/180)*sin(dlng/2)^2
      crow <- R * 2 * atan2(sqrt(a), sqrt(1-a))
      if (crow > MAX_ROUTE_KM) {
        showNotification(
          paste0("Distance exceeds ", MAX_ROUTE_KM, " km. Please choose closer locations."),
          type = "warning", duration = 5)
        return()
      }
      
      incProgress(0.4, detail = "Calculating routes...")
      routes <- generate_routes(
        og, dg,
        input$vehicle_type,
        input$fuel_type,
        input$transmission   # ✅ passed
      )
      route_data(routes)
      
      leafletProxy("india_map") %>%
        clearMarkers() %>%
        clearShapes() %>%
        addMarkers(lng = og$lng, lat = og$lat,
                   popup = paste0("<b>Origin:</b> ", trimws(input$origin))) %>%
        addMarkers(lng = dg$lng, lat = dg$lat,
                   popup = paste0("<b>Destination:</b> ", trimws(input$destination))) %>%
        fitBounds(
          lng1 = min(og$lng, dg$lng) - 0.5, lat1 = min(og$lat, dg$lat) - 0.5,
          lng2 = max(og$lng, dg$lng) + 0.5, lat2 = max(og$lat, dg$lat) + 0.5
        )
      
      eco_route <- routes[[3]]
      if (!is.null(eco_route$polyline)) {
        poly <- eco_route$polyline
        leafletProxy("india_map") %>%
          addPolylines(lng = poly[,1], lat = poly[,2],
                       color = "#2D5A30", weight = 4, opacity = 0.7)
      }
    })
    
  })
  
  # EVERYTHING BELOW THIS IS UNCHANGED FROM YOUR ORIGINAL FILE
  
  output$route_results_ui <- renderUI({
    routes <- route_data()
    if (is.null(routes)) return(NULL)
    
    sel        <- selected_route()
    icon_label <- list(fastest = "\u26A1", shortest = "\U0001F4CD", eco = "\U0001F33F")
    ns         <- session$ns
    
    card_class <- function(type) {
      base <- paste0("route-card route-card-", type)
      if (!is.null(sel) && sel$type == type) paste0(base, " route-card-selected") else base
    }
    
    make_card <- function(r) {
      btn_label   <- if (!is.null(sel) && sel$type == r$type) "\u2713 Selected" else "Choose This Route"
      btn_class   <- if (!is.null(sel) && sel$type == r$type) "btn-select-route btn-selected" else "btn-select-route"
      score_color <- if (r$score >= 0) "score-positive" else "score-negative"
      score_label <- if (r$score >= 0) paste0("+", r$score, " pts") else paste0(r$score, " pts")
      
      div(class = card_class(r$type),
          div(class = "route-card-header",
              div(class = "route-icon", icon_label[[r$type]]),
              span(class = "route-card-title", r$label),
              span(class = paste("route-score-badge", score_color), score_label)
          ),
          p(class = "route-card-desc", r$desc),
          div(class = "route-stats",
              div(class = "route-stat",
                  span(class = "stat-value", paste0(r$distance, " km")),
                  span(class = "stat-label", "Distance")
              ),
              div(class = "route-stat",
                  span(class = "stat-value", paste0(r$duration, " min")),
                  span(class = "stat-label", "Duration")
              ),
              div(class = "route-stat co2-stat",
                  span(class = "stat-value", paste0(r$co2, " kg")),
                  span(class = "stat-label", "CO\u2082 emitted")
              )
          ),
          actionButton(ns(paste0("select_", r$type)), btn_label, class = btn_class)
      )
    }
    
    tagList(
      div(class = "route-cards-wrapper",
          h3(class = "routes-heading", "Choose Your Route"),
          div(class = "route-cards-grid", tagList(lapply(routes, make_card)))
      )
    )
    
  })
  
  output$action_bar_ui <- renderUI({
    sel <- selected_route()
    if (is.null(sel)) return(NULL)
    
    ns          <- session$ns
    score_label <- if (sel$score >= 0) paste0("+", sel$score, " pts") else paste0(sel$score, " pts")
    
    div(class = "route-action-bar",
        actionButton(ns("reached_btn"),
                     paste0("\u2713 I've Arrived — Save ", score_label),
                     class = "btn-reached"),
        actionButton(ns("cancel_route_btn"), "Cancel", class = "btn-cancel-route")
    )
    
  })
  
  observe({
    routes <- route_data()
    if (is.null(routes)) return()
    
    for (route_type in c("fastest", "shortest", "eco")) {
      local({
        rt <- route_type
        observeEvent(input[[paste0("select_", rt)]], {
          routes <- route_data()
          req(routes)
          chosen <- Filter(function(r) r$type == rt, routes)[[1]]
          selected_route(chosen)
          
          if (!is.null(chosen$polyline)) {
            poly  <- chosen$polyline
            color <- switch(rt,
                            fastest  = "#E8896A",
                            shortest = "#D4A857",
                            eco      = "#2D5A30"
            )
            leafletProxy("india_map") %>%
              clearShapes() %>%
              addPolylines(lng = poly[,1], lat = poly[,2],
                           color = color, weight = 5, opacity = 0.8)
          }
        }, ignoreInit = TRUE, ignoreNULL = TRUE)
      })
    }
    
  })
  
  observeEvent(input$cancel_route_btn, {
    selected_route(NULL)
  }, ignoreNULL = TRUE)
  
  observeEvent(input$reached_btn, {
    sel   <- isolate(selected_route())
    uname <- session_state$username
    
    if (is.null(sel)) {
      showNotification("Please select a route first.", type = "warning")
      return()
    }
    
    db_save_route(
      username     = uname,
      origin       = trimws(isolate(input$origin)),
      destination  = trimws(isolate(input$destination)),
      vehicle_type = isolate(input$vehicle_type),
      fuel_type    = isolate(input$fuel_type),
      route_type   = sel$label,
      distance_km  = sel$distance,
      duration_min = sel$duration,
      co2_kg       = sel$co2,
      score        = sel$score
    )
    
    db_update_score(uname, sel$score)
    session_state$score <- db_get_score(uname)
    
    score_label <- if (sel$score >= 0) paste0("+", sel$score) else as.character(sel$score)
    showNotification(
      paste0("\u2B50 ", score_label, " points! Trip saved."),
      type = "message", duration = 4
    )
    
    route_data(NULL)
    selected_route(NULL)
    
    leafletProxy("india_map") %>%
      clearMarkers() %>%
      clearShapes() %>%
      setView(lng = INDIA_CENTER[2], lat = INDIA_CENTER[1], zoom = INDIA_ZOOM)
    
  }, ignoreNULL = TRUE)
}