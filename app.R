# =============================================================================
# app.R — EcoRoute India
# Run with: shiny::runApp("EcoFriendlyRouteOptimizer_India")
# =============================================================================
source("global.R")
source("modules/login_module.R")
source("modules/signup_module.R")
source("modules/dashboard_module.R")

# =============================================================================
# UI
# =============================================================================
ui <- fluidPage(
  title = "EcoRoute India \U{2014} Eco-Friendly Route Optimizer",
  tags$head(
    tags$link(rel = "stylesheet", href = "styles.css"),
    # Pressing Enter in the login or sign-up form clicks its button. The
    # change event sends the typed value to Shiny right away, before the click.
    tags$script(HTML("
      $(document).on('keydown', '.auth-form input', function(e) {
        if (e.key !== 'Enter') return;
        e.preventDefault();
        $(this).trigger('change');
        $(this).closest('.auth-form').find('.btn-auth-pill').trigger('click');
      });
    ")),
    tags$link(
      rel  = "stylesheet",
      href = "https://fonts.googleapis.com/css2?family=DM+Serif+Display&family=DM+Sans:wght@300;400;500;600&display=swap"
    )
  ),
  uiOutput("page_router")
)

# =============================================================================
# SERVER
# =============================================================================
server <- function(input, output, session) {
  
  session_state <- reactiveValues(
    logged_in = FALSE,
    username  = NULL,
    score     = 0L,       # \U{2190} was missing, causes issues in dashboard
    page      = "login"
  )
  
  output$page_router <- renderUI({
    if (!session_state$logged_in) {
      if (session_state$page == "signup") {
        signupUI("signup")
      } else {
        loginUI("login")
      }
    } else {
      dashboardUI("dashboard")
    }
  })
  
  # Modules always active so observers persist across page switches
  loginServer("login",         session_state)
  signupServer("signup",       session_state)
  dashboardServer("dashboard", session_state)
}

# =============================================================================
# LAUNCH
# =============================================================================
shinyApp(ui = ui, server = server)
