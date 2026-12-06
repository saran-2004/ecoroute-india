# =============================================================================
# db.R — EcoRoute India
# Schema creation, connection helper, and query functions
# =============================================================================

db_path <- "ecoroute.db"

# -----------------------------------------------------------------------------
# SCHEMA INIT
# -----------------------------------------------------------------------------
init_db <- function() {
  message("[DB] Initialising schema...")
  con <- dbConnect(RSQLite::SQLite(), db_path)
  
  dbExecute(con, "
    CREATE TABLE IF NOT EXISTS users (
      id       INTEGER PRIMARY KEY AUTOINCREMENT,
      username TEXT    UNIQUE NOT NULL,
      password TEXT    NOT NULL,
      score    INTEGER NOT NULL DEFAULT 0
    )
  ")
  
  dbExecute(con, "
    CREATE TABLE IF NOT EXISTS routes (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      username     TEXT    NOT NULL,
      origin       TEXT    NOT NULL,
      destination  TEXT    NOT NULL,
      vehicle_type TEXT    NOT NULL,
      fuel_type    TEXT    NOT NULL,
      route_type   TEXT    NOT NULL,
      distance_km  REAL    NOT NULL,
      duration_min REAL    NOT NULL,
      co2_kg       REAL    NOT NULL,
      score        INTEGER NOT NULL,
      timestamp    TEXT    NOT NULL DEFAULT (datetime('now','localtime'))
    )
  ")
  
  dbDisconnect(con)
  message("[DB] Schema ready")
}

init_db()

# -----------------------------------------------------------------------------
# CONNECTION HELPER
# -----------------------------------------------------------------------------
get_con <- function() dbConnect(RSQLite::SQLite(), db_path)

# -----------------------------------------------------------------------------
# QUERY HELPERS
# -----------------------------------------------------------------------------
db_get_user <- function(username) {
  con <- get_con()
  res <- dbGetQuery(con, "SELECT * FROM users WHERE username = ?",
                    params = list(username))
  dbDisconnect(con)
  if (nrow(res) == 0) NULL else as.list(res[1, ])
}

db_create_user <- function(username, password) {
  con <- get_con()
  tryCatch({
    hashed <- password_store(password)
    dbExecute(con,
              "INSERT INTO users (username, password, score) VALUES (?, ?, 0)",
              params = list(username, hashed))
    dbDisconnect(con)
    message(sprintf("[DB] New user created: '%s'", username))
    TRUE
  }, error = function(e) {
    message(sprintf("[DB] Failed to create user '%s' — %s", username, e$message))
    dbDisconnect(con)
    FALSE
  })
}

db_verify_password <- function(username, password) {
  user <- db_get_user(username)
  if (is.null(user)) {
    message(sprintf("[DB] Login failed — user '%s' not found", username))
    return(FALSE)
  }
  result <- tryCatch(password_verify(user$password, password), error = function(e) FALSE)
  if (result) {
    message(sprintf("[DB] Login OK — '%s'", username))
  } else {
    message(sprintf("[DB] Login failed — wrong password for '%s'", username))
  }
  result
}

db_save_route <- function(username, origin, destination,
                          vehicle_type, fuel_type, route_type,
                          distance_km, duration_min, co2_kg, score) {
  con <- get_con()
  dbExecute(con,
            "INSERT INTO routes
       (username, origin, destination, vehicle_type, fuel_type, route_type,
        distance_km, duration_min, co2_kg, score)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            params = list(username, origin, destination,
                          vehicle_type, fuel_type, route_type,
                          distance_km, duration_min, co2_kg, score))
  dbDisconnect(con)
  message(sprintf("[DB] Route saved for '%s' — %s, %.1f km, %.3f kg CO2, %+d pts",
                  username, route_type, distance_km, co2_kg, score))
}

db_update_score <- function(username, add_score) {
  con <- get_con()
  dbExecute(con,
            "UPDATE users SET score = score + ? WHERE username = ?",
            params = list(add_score, username))
  dbDisconnect(con)
  message(sprintf("[DB] Score updated for '%s' — %+d pts", username, add_score))
}

db_get_user_routes <- function(username) {
  con <- get_con()
  res <- dbGetQuery(con,
                    "SELECT origin                           AS 'Origin',
            destination                      AS 'Destination',
            vehicle_type || ' ' || fuel_type AS 'Vehicle',
            route_type                       AS 'Route Type',
            ROUND(distance_km, 1)            AS 'Distance (km)',
            ROUND(duration_min, 0)           AS 'Duration (min)',
            ROUND(co2_kg, 3)                 AS 'CO\u2082 (kg)',
            score                            AS 'Points',
            timestamp                        AS 'Date / Time'
     FROM routes WHERE username = ?
     ORDER BY id DESC",
                    params = list(username))
  dbDisconnect(con)
  res
}

db_get_leaderboard <- function() {
  con <- get_con()
  res <- dbGetQuery(con,
                    "SELECT ROW_NUMBER() OVER (ORDER BY score DESC) AS 'Rank',
            username AS 'Username',
            score    AS 'Score'
     FROM users ORDER BY score DESC")
  dbDisconnect(con)
  res
}

db_get_score <- function(username) {
  con <- get_con()
  res <- dbGetQuery(con,
                    "SELECT score FROM users WHERE username = ?",
                    params = list(username))
  dbDisconnect(con)
  if (nrow(res) == 0) 0L else as.integer(res$score[1])
}

# -----------------------------------------------------------------------------
# QUERY HELPERS
# -----------------------------------------------------------------------------
db_get_user <- function(username) {
  con <- get_con()
  res <- dbGetQuery(con, "SELECT * FROM users WHERE username = ?",
                    params = list(username))
  dbDisconnect(con)
  if (nrow(res) == 0) NULL else as.list(res[1, ])
}

db_create_user <- function(username, password) {
  con <- get_con()
  tryCatch({
    hashed <- password_store(password)
    dbExecute(con,
              "INSERT INTO users (username, password, score) VALUES (?, ?, 0)",
              params = list(username, hashed))
    dbDisconnect(con)
    message(sprintf("[DB] New user created: '%s'", username))
    TRUE
  }, error = function(e) {
    message(sprintf("[DB] Failed to create user '%s' — %s", username, e$message))
    dbDisconnect(con)
    FALSE
  })
}

db_verify_password <- function(username, password) {
  user <- db_get_user(username)
  if (is.null(user)) {
    message(sprintf("[DB] Login failed — user '%s' not found", username))
    return(FALSE)
  }
  result <- tryCatch(password_verify(user$password, password), error = function(e) FALSE)
  if (result) {
    message(sprintf("[DB] Login OK — '%s'", username))
  } else {
    message(sprintf("[DB] Login failed — wrong password for '%s'", username))
  }
  result
}

db_save_route <- function(username, origin, destination,
                          vehicle_type, fuel_type, route_type,
                          distance_km, duration_min, co2_kg, score) {
  con <- get_con()
  dbExecute(con,
            "INSERT INTO routes
       (username, origin, destination, vehicle_type, fuel_type, route_type,
        distance_km, duration_min, co2_kg, score)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            params = list(username, origin, destination,
                          vehicle_type, fuel_type, route_type,
                          distance_km, duration_min, co2_kg, score))
  dbDisconnect(con)
  message(sprintf("[DB] Route saved for '%s' — %s, %.1f km, %.3f kg CO2, %+d pts",
                  username, route_type, distance_km, co2_kg, score))
}

db_update_score <- function(username, add_score) {
  con <- get_con()
  dbExecute(con,
            "UPDATE users SET score = score + ? WHERE username = ?",
            params = list(add_score, username))
  dbDisconnect(con)
  message(sprintf("[DB] Score updated for '%s' — %+d pts", username, add_score))
}

db_get_user_routes <- function(username) {
  con <- get_con()
  res <- dbGetQuery(con,
                    "SELECT origin                           AS 'Origin',
            destination                      AS 'Destination',
            vehicle_type || ' ' || fuel_type AS 'Vehicle',
            route_type                       AS 'Route Type',
            ROUND(distance_km, 1)            AS 'Distance (km)',
            ROUND(duration_min, 0)           AS 'Duration (min)',
            ROUND(co2_kg, 3)                 AS 'CO\u2082 (kg)',
            score                            AS 'Points',
            timestamp                        AS 'Date / Time'
     FROM routes WHERE username = ?
     ORDER BY id DESC",
                    params = list(username))
  dbDisconnect(con)
  res
}

db_get_leaderboard <- function() {
  con <- get_con()
  res <- dbGetQuery(con,
                    "SELECT ROW_NUMBER() OVER (ORDER BY score DESC) AS 'Rank',
            username AS 'Username',
            score    AS 'Score'
     FROM users ORDER BY score DESC")
  dbDisconnect(con)
  res
}

db_get_score <- function(username) {
  con <- get_con()
  res <- dbGetQuery(con,
                    "SELECT score FROM users WHERE username = ?",
                    params = list(username))
  dbDisconnect(con)
  if (nrow(res) == 0) 0L else as.integer(res$score[1])
}