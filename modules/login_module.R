# =============================================================================
# modules/login_module.R
# =============================================================================
loginUI <- function(id) {
  ns <- NS(id)
  tagList(
    div(class = "auth-wrapper auth-wrapper-login",
        div(class = "auth-card",
            h1(class = "auth-title", "Login"),
            div(class = "auth-form",
                div(class = "form-group",
                    tags$label("Username", `for` = ns("username")),
                    textInput(ns("username"), label = NULL, placeholder = "")
                ),
                div(class = "form-group",
                    tags$label("Password", `for` = ns("password")),
                    passwordInput(ns("password"), label = NULL, placeholder = "")
                ),
                div(class = "auth-error", uiOutput(ns("login_error"))),
                actionButton(ns("login_btn"), "Log in", class = "btn-auth-pill"),
                div(class = "auth-switch",
                    span("Don't have an account? "),
                    actionLink(ns("go_signup"), "Register", class = "link-eco")
                )
            ),
            #div(class = "demo-hint",
            #p("Demo: ", tags$strong("demo_user"), " / ", tags$strong("demo123"))
            #)
        )
    )
  )
}
loginServer <- function(id, session_state) {
  moduleServer(id, function(input, output, session) {
    output$login_error <- renderUI({ NULL })
    observeEvent(input$login_btn, {
      req(input$username, input$password)
      uname <- trimws(input$username)
      pword <- input$password
      user_record <- db_get_user(uname)
      if (is.null(user_record)) {
        output$login_error <- renderUI({
          div(class = "error-msg", "Username not found. Please check and try again.")
        })
        return()
      }
      if (!db_verify_password(uname, pword)) {
        output$login_error <- renderUI({
          div(class = "error-msg", "Incorrect password. Please try again.")
        })
        return()
      }
      session_state$logged_in   <- TRUE
      session_state$username    <- uname
      session_state$score       <- as.integer(user_record$score)
      session_state$page        <- "dashboard"
      showNotification(
        paste0("Welcome back, ", uname, "!"),
        type = "message", duration = 3
      )
    })
    observeEvent(input$go_signup, {
      session_state$page <- "signup"
    })
  })
}