# =============================================================================
# modules/tab_history.R — My Past Routes Tab
# =============================================================================

# -----------------------------------------------------------------------------
# UI
# -----------------------------------------------------------------------------
tabHistoryUI <- function(ns) {
  tabPanel("My Past Routes",
           div(class = "tab-content-wrapper",
               div(class = "panel-card",
                   h3(class = "panel-title", "Your Route History"),
                   p(class = "panel-subtitle", "Every trip you've completed and saved."),
                   br(),
                   DTOutput(ns("past_routes_table"))
               )
           )
  )
}

# -----------------------------------------------------------------------------
# SERVER
# -----------------------------------------------------------------------------
tabHistoryServer <- function(input, output, session, session_state) {
  
  output$past_routes_table <- renderDT({
    session_state$score  # reactive dependency — refreshes after a trip is saved
    
    df <- db_get_user_routes(session_state$username)
    
    if (nrow(df) == 0) {
      df <- data.frame(Message = "No routes saved yet. Plan your first trip!")
    }
    
    datatable(df,
              class    = "eco-table",
              rownames = FALSE,
              options  = list(pageLength = 10, dom = "tip", scrollX = TRUE)
    )
  })
}