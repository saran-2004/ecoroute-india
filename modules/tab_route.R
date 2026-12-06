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
                           div(class = "form-group map-pick-group",
                               tags$label("Clicking the map sets"),
                               radioButtons(ns("map_pick"), label = NULL, inline = TRUE,
                                            choices = c("Origin" = "origin",
                                                        "Destination" = "destination"),
                                            selected = "origin")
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
                               p("Type Indian cities or landmarks, or click the map to
            drop the origin and destination. Click a route line on the map, or
            a route card, to choose it.")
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
  picked         <- reactiveValues(origin = NULL, destination = NULL)

  ROUTE_COLORS <- c(fastest = "#E8896A", shortest = "#D4A857", eco = "#2D5A30",
                    alt1 = "#5B8A9A", alt2 = "#8A6FA8")

  # Draws all three routes; the selected one (eco by default) is drawn on top
  # and thicker. Each line has a layerId so clicking it selects that route.
  draw_routes <- function(routes, selected_type = NULL) {
    proxy <- leafletProxy("india_map") %>% clearGroup("routes")
    focus <- if (is.null(selected_type)) "eco" else selected_type
    types <- vapply(routes, function(r) r$type, character(1))
    order <- c(setdiff(types, focus), focus)
    for (t in order) {
      r <- routes[[which(types == t)]]
      if (is.null(r$polyline)) next
      is_focus <- t == focus
      proxy <- proxy %>%
        addPolylines(lng = r$polyline[, 1], lat = r$polyline[, 2],
                     layerId = t, group = "routes",
                     color   = ROUTE_COLORS[[t]],
                     weight  = if (is_focus) 6 else 4,
                     opacity = if (is_focus) 0.9 else 0.5,
                     # stop a line click from also counting as a map click
                     options = pathOptions(bubblingMouseEvents = FALSE),
                     label   = sprintf("%s \U{2014} %s km, %s min (click to choose)",
                                       r$label, r$distance, r$duration),
                     highlightOptions = highlightOptions(weight = 8, opacity = 1,
                                                         bringToFront = TRUE))
    }
    proxy
  }

  draw_point <- function(which, lat, lng, label) {
    leafletProxy("india_map") %>%
      removeMarker(which) %>%
      addMarkers(lng = lng, lat = lat, layerId = which, group = "points",
                 label = paste0(tools::toTitleCase(which), ": ", label))
  }

  select_route <- function(rt) {
    routes <- route_data()
    req(routes)
    chosen <- Filter(function(r) r$type == rt, routes)
    req(length(chosen) > 0)
    selected_route(chosen[[1]])
    draw_routes(routes, rt)
  }

  # Click on the map: drop the origin or destination there
  observeEvent(input$india_map_click, {
    click <- input$india_map_click
    which <- input$map_pick %||% "origin"
    label <- reverse_geocode(click$lat, click$lng)
    picked[[which]] <- list(lat = click$lat, lng = click$lng, found = TRUE,
                            label = label)
    updateTextInput(session, which, value = label)
    draw_point(which, click$lat, click$lng, label)
    if (which == "origin") {
      updateRadioButtons(session, "map_pick", selected = "destination")
    }
  })

  # Click on a route line: choose that route
  observeEvent(input$india_map_shape_click, {
    id <- input$india_map_shape_click$id
    if (!is.null(id) && id %in% names(ROUTE_COLORS)) select_route(id)
  })

  # Base map
  output$india_map <- renderLeaflet({
    leaflet() %>%
      # OpenStreetMap tiles need no key (CARTO basemaps now require one)
      addTiles() %>%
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
      # Use the map-clicked point if the box still holds its label
      from_pick <- function(which) {
        p <- picked[[which]]
        if (!is.null(p) && identical(trimws(input[[which]]), p$label)) p else NULL
      }
      og <- from_pick("origin") %||% geocode_location(trimws(input$origin))
      if (!og$found) {
        showNotification(
          "Could not find origin. Try a city name like 'Mumbai' or 'Delhi'.",
          type = "error", duration = 5)
        return()
      }
      origin_geo(og)
      
      incProgress(0.2, detail = "Geocoding destination...")
      dg <- from_pick("destination") %||% geocode_location(trimws(input$destination))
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
        input$transmission   # \U{2705} passed
      )
      route_data(routes)
      
      draw_point("origin", og$lat, og$lng, trimws(input$origin))
      draw_point("destination", dg$lat, dg$lng, trimws(input$destination))
      leafletProxy("india_map") %>%
        fitBounds(
          lng1 = min(og$lng, dg$lng) - 0.5, lat1 = min(og$lat, dg$lat) - 0.5,
          lng2 = max(og$lng, dg$lng) + 0.5, lat2 = max(og$lat, dg$lat) + 0.5
        )
      draw_routes(routes)
    })
    
  })
  
  output$route_results_ui <- renderUI({
    routes <- route_data()
    if (is.null(routes)) return(NULL)
    
    sel        <- selected_route()
    icon_label <- list(fastest = "\u26A1", shortest = "\U0001F4CD", eco = "\U0001F33F",
                       alt1 = "\U0001F6E3", alt2 = "\U0001F6E3")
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
                     paste0("\u2713 I've Arrived \U{2014} Save ", score_label),
                     class = "btn-reached"),
        actionButton(ns("cancel_route_btn"), "Cancel", class = "btn-cancel-route")
    )
    
  })
  
  # Route selection handlers are registered once per session. Registering them
  # inside an observe() added a fresh copy on every search, so one click ran
  # several times after a few searches.
  for (route_type in names(ROUTE_COLORS)) {
    local({
      rt <- route_type
      observeEvent(input[[paste0("select_", rt)]], {
        select_route(rt)
      }, ignoreInit = TRUE, ignoreNULL = TRUE)
    })
  }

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
    picked$origin <- NULL
    picked$destination <- NULL
    updateRadioButtons(session, "map_pick", selected = "origin")

    leafletProxy("india_map") %>%
      clearMarkers() %>%
      clearShapes() %>%
      setView(lng = INDIA_CENTER[2], lat = INDIA_CENTER[1], zoom = INDIA_ZOOM)
    
  }, ignoreNULL = TRUE)
}
