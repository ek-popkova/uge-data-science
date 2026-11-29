# utils_modules.R -- keep one broken module from taking the app down (owner: D)
#
# app.R starts every module through these two helpers. If a module's UI or server
# function fails when it starts (a data file that is missing or renamed, a typo, ...),
# the error is written to the log and shown inside that module's own tab; the other
# tabs keep working.
#
# Convention: the `value` of a module's nav_panel() is the same as the module's id
# ("transit", "road", ...), because the error message is placed in the tab with that value.
#
# NOTE: this file is sourced before app.R attaches any package, so it only defines
# functions and refers to packages with `pkg::fun`.

# The card shown in a tab whose module failed.
module_error_card <- function(id, message) {
  bslib::card(
    class = "border-danger",
    bslib::card_header(class = "bg-danger text-white", "This tab could not be loaded"),
    bslib::card_body(
      shiny::p("The module '", id, "' failed to start. The other tabs are not affected."),
      shiny::tags$pre(message),
      shiny::p(class = "text-muted small",
               "Common causes: a data file of the module is missing or has another name ",
               "(see read_app_data() in the module), or the file was not committed.")
    )
  )
}

# Call `ui_fun(id)`. On failure return a tab with the same title that shows the error.
module_ui_or_error <- function(ui_fun, id, title) {
  tryCatch(
    ui_fun(id),
    error = function(e) {
      message("Module '", id, "': the UI failed: ", conditionMessage(e))
      bslib::nav_panel(title = title, value = id,
                       module_error_card(id, conditionMessage(e)))
    }
  )
}

# Call `server_fun(id, shared)`. On failure log the error and put the error card at the
# top of the tab `id`. Returns the server's value, or NULL after a failure.
run_module_server <- function(server_fun, id, shared,
                              session = shiny::getDefaultReactiveDomain()) {
  tryCatch(
    server_fun(id, shared),
    error = function(e) {
      message("Module '", id, "': the server failed: ", conditionMessage(e))
      try(shiny::insertUI(
        selector = sprintf('.tab-pane[data-value="%s"]', id),
        where = "afterBegin",
        ui = module_error_card(id, conditionMessage(e)),
        immediate = TRUE, session = session
      ), silent = TRUE)
      invisible(NULL)
    }
  )
}
