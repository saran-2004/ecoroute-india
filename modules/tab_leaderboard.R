# =============================================================================
# modules/tab_leaderboard.R — India Eco Leaderboard Tab
# =============================================================================

# -----------------------------------------------------------------------------
# UI
# -----------------------------------------------------------------------------
tabLeaderboardUI <- function(ns) {
  tabPanel("India Eco Leaderboard",
           div(class = "tab-content-wrapper",
               div(class = "panel-card",
                   h3(class = "panel-title", "\U0001F3C6 India Eco Mobility Leaderboard"),
                   p(class = "panel-subtitle",
                     "Ranked by total eco score. Earn points by choosing greener routes and vehicles."),
                   br(),
                   DTOutput(ns("leaderboard_table"))
               )
           )
  )
}

# -----------------------------------------------------------------------------
# SERVER
# -----------------------------------------------------------------------------
tabLeaderboardServer <- function(input, output, session, session_state) {
  
  output$leaderboard_table <- renderDT({
    session_state$score  # reactive dependency — refreshes when score changes
    
    df <- db_get_leaderboard()
    
    datatable(df,
              class    = "eco-table",
              rownames = FALSE,
              options  = list(pageLength = 15, dom = "tip")
    )
  })
}