# =============================================================================
# modules/dashboard_module.R — Dashboard Module Orchestrator
# Sources: tab_route.R, tab_history.R, tab_leaderboard.R
# =============================================================================

# Null-coalescing helper
`%||%` <- function(a, b) if (!is.null(a)) a else b

# -----------------------------------------------------------------------------
# UI
# -----------------------------------------------------------------------------
dashboardUI <- function(id) {
  ns <- NS(id)
  
  tagList(
    # Top nav bar
    div(class = "topnav",
        div(class = "topnav-brand",
            img(src = "logo.png", height = "40px"),
            span("EcoRoute India")
        ),
        div(class = "topnav-right",
            div(class = "user-badge",
                div(class = "user-badge-info",
                    span(class = "user-badge-name",
                         textOutput(ns("display_username"), inline = TRUE)),
                    span(class = "user-badge-score",
                         uiOutput(ns("display_score"), inline = TRUE))
                )
            ),
            actionButton(ns("logout_btn"), "Logout", class = "btn-logout")
        )
    ),
    
    # Main content
    div(class = "dashboard-body",
        tabsetPanel(id = ns("main_tabs"), type = "pills",
                    tabRouteUI(ns),
                    tabHistoryUI(ns),
                    tabLeaderboardUI(ns)
        )
    )
  )
}

# -----------------------------------------------------------------------------
# SERVER
# -----------------------------------------------------------------------------
dashboardServer <- function(id, session_state) {
  moduleServer(id, function(input, output, session) {
    
    # Top-nav outputs
    output$display_username <- renderText({
      session_state$username %||% ""
    })
    
    output$display_score <- renderUI({
      score <- session_state$score %||% 0L
      HTML(paste0("\u2B50 <span class='score-count'>", score, "</span> pts"))
    })
    
    # Logout
    observeEvent(input$logout_btn, {
      session_state$logged_in <- FALSE
      session_state$username  <- NULL
      session_state$score     <- 0L
      session_state$page      <- "login"
    })
    
    # Delegate to tab servers
    tabRouteServer(input, output, session, session_state)
    tabHistoryServer(input, output, session, session_state)
    tabLeaderboardServer(input, output, session, session_state)
    
  })
}