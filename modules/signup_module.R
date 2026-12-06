# =============================================================================
# modules/signup_module.R
# =============================================================================
signupUI <- function(id) {
  ns <- NS(id)
  tagList(
    div(class = "auth-wrapper auth-wrapper-signup",
        div(class = "auth-card",
            h1(class = "auth-title", "Register"),
            div(class = "auth-form",
                div(class = "form-group",
                    tags$label("Username", `for` = ns("new_username")),
                    textInput(ns("new_username"), label = NULL, placeholder = "")
                ),
                div(class = "form-group",
                    tags$label("Password", `for` = ns("new_password")),
                    passwordInput(ns("new_password"), label = NULL, placeholder = "")
                ),
                div(class = "auth-error", uiOutput(ns("signup_error"))),
                actionButton(ns("signup_btn"), "Create Account", class = "btn-auth-pill"),
                div(class = "auth-switch",
                    span("Already have an account? "),
                    actionLink(ns("go_login"), "Log in", class = "link-eco")
                )
            )
        )
    )
  )
}

signupServer <- function(id, session_state) {
  moduleServer(id, function(input, output, session) {
    output$signup_error <- renderUI({ NULL })
    
    observeEvent(input$signup_btn, {
      uname <- trimws(input$new_username)
      pword <- input$new_password
      
      if (nchar(uname) < 3) {
        output$signup_error <- renderUI({
          div(class = "error-msg", "Username must be at least 3 characters long.")
        })
        return()
      }
      if (grepl("[^a-zA-Z0-9_]", uname)) {
        output$signup_error <- renderUI({
          div(class = "error-msg", "Username can only contain letters, numbers, and underscores.")
        })
        return()
      }
      if (!is.null(db_get_user(uname))) {
        output$signup_error <- renderUI({
          div(class = "error-msg", "This username is already taken. Please choose another.")
        })
        return()
      }
      if (nchar(pword) < 6) {
        output$signup_error <- renderUI({
          div(class = "error-msg", "Password must be at least 6 characters long.")
        })
        return()
      }
      
      success <- db_create_user(uname, pword)
      if (!success) {
        output$signup_error <- renderUI({
          div(class = "error-msg", "Could not create account. Please try again.")
        })
        return()
      }
      
      session_state$logged_in <- TRUE
      session_state$username  <- uname
      session_state$score     <- 0L
      session_state$page      <- "dashboard"
      
      showNotification(
        paste0("Account created! Welcome, ", uname, "."),
        type = "message", duration = 3
      )
    })
    
    observeEvent(input$go_login, {
      session_state$page <- "login"
    })
  })
}