# app.R
# Visor SQL premium (B/N) sobre CSV con Shiny + DuckDB
# Publicable en shinyapps.io (sin rutas Windows absolutas)
# Cambios incluidos:
# - Botón "Ejecutar completo" y "Exportar" cerca del editor SQL
# - Resultado arriba, Log abajo
# - Zoom editor SQL (A−/A+)
# - Zoom resultado (A−/A+) + tamaño compacto por defecto
# - Título pestaña: "SQL Abrego"
# - Watermark: "ELIAS ABREGO 2026"

library(shiny)
library(DBI)
library(duckdb)
library(DT)
library(shinyAce)

queries <- c(
  "1. Primer JOIN" = paste(
    "SELECT s.fecha, t.tienda, p.producto, s.unidades,",
    "       s.unidades * p.precio AS importe_mxn",
    "FROM ventas AS s",
    "JOIN tiendas AS t USING (tienda_id)",
    "JOIN productos AS p USING (producto_id)",
    "ORDER BY s.fecha, t.tienda, p.producto",
    sep = "\n"
  ),
  "2. Ventas por tienda" = paste(
    "SELECT t.tienda, SUM(s.unidades) AS unidades,",
    "       SUM(s.unidades * p.precio) AS total_mxn",
    "FROM ventas AS s",
    "JOIN tiendas AS t USING (tienda_id)",
    "JOIN productos AS p USING (producto_id)",
    "GROUP BY t.tienda",
    "ORDER BY total_mxn DESC, t.tienda",
    sep = "\n"
  ),
  "3. Productos sin inventario" = paste(
    "SELECT i.fecha, t.tienda, p.producto, i.existencias",
    "FROM inventario AS i",
    "JOIN tiendas AS t USING (tienda_id)",
    "JOIN productos AS p USING (producto_id)",
    "WHERE i.existencias = 0",
    "ORDER BY i.fecha, t.tienda, p.producto",
    sep = "\n"
  )
)

DATA_DIR <- "data"

list_tables_duckdb <- function(con) dbGetQuery(con, "SHOW TABLES")$name

describe_table_duckdb <- function(con, table) {
  dbGetQuery(con, paste("DESCRIBE", dbQuoteIdentifier(con, table)))
}

init_duckdb <- function() {
  paths <- list.files(DATA_DIR, pattern = "\\.csv$", full.names = TRUE)
  if (!length(paths)) stop("Agrega al menos un CSV en la carpeta data.", call. = FALSE)

  con <- dbConnect(duckdb::duckdb(), dbdir = ":memory:",
                   config = list(enable_external_access = "false"))
  ready <- FALSE
  on.exit(if (!ready) dbDisconnect(con, shutdown = TRUE), add = TRUE)
  for (path in paths) {
    table <- tools::file_path_sans_ext(basename(path))
    data <- read.csv(path, fileEncoding = "UTF-8", check.names = FALSE)
    if (table %in% c("ventas", "inventario") && "fecha" %in% names(data)) {
      data$fecha <- as.Date(data$fecha, format = "%Y-%m-%d")
    }
    dbWriteTable(con, table, data)
  }
  ready <- TRUE
  con
}

# -------------------------------------------------------------------
# UI (B/N premium)
# -------------------------------------------------------------------

premium_css <- "
:root{
  --bg0:#070707;
  --bg1:#0c0c0c;
  --bg2:#111111;
  --edge:#2a2a2a;
  --edge2:#3a3a3a;
  --txt:#f2f2f2;
  --muted:#b7b7b7;
  --shadow:rgba(0,0,0,0.60);
  --mono: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, 'Liberation Mono', 'Courier New', monospace;
  --sans: system-ui, -apple-system, Segoe UI, Roboto, Ubuntu, Cantarell, 'Helvetica Neue', Arial, 'Noto Sans', sans-serif;
}

html, body { height: 100%; }
body{
  background:
    radial-gradient(1100px 700px at 20% 0%, rgba(255,255,255,0.04), transparent 60%),
    radial-gradient(900px 600px at 80% 10%, rgba(255,255,255,0.03), transparent 65%),
    linear-gradient(180deg, var(--bg0) 0%, var(--bg1) 55%, var(--bg0) 100%);
  color: var(--txt);
  font-family: var(--sans);
  padding-bottom: 70px;
}

h4{ color: var(--txt); font-weight: 650; letter-spacing: 0.02em; margin-top: 0; }

.well{
  background: linear-gradient(180deg, rgba(20,20,20,0.92), rgba(12,12,12,0.92)) !important;
  border: 1px solid var(--edge) !important;
  border-radius: 16px;
  box-shadow: 0 14px 30px var(--shadow);
  color: var(--txt) !important;
}

.form-control, select{
  background: rgba(10,10,10,0.92) !important;
  color: var(--txt) !important;
  border: 1px solid var(--edge2) !important;
  border-radius: 12px !important;
}

.btn{
  background: linear-gradient(180deg, rgba(26,26,26,0.95), rgba(16,16,16,0.95));
  color: var(--txt);
  border: 1px solid var(--edge2);
  border-radius: 12px;
  padding: 8px 12px;
  box-shadow: 0 10px 20px rgba(0,0,0,0.35);
}
.btn:hover{
  border-color: rgba(255,255,255,0.35);
  box-shadow: 0 12px 26px rgba(0,0,0,0.45);
  color: #ffffff;
}

label{ color: var(--muted); font-weight: 500; }

table.dataTable { color: var(--txt) !important; }
.dataTables_wrapper .dataTables_info,
.dataTables_wrapper .dataTables_paginate,
.dataTables_wrapper .dataTables_filter,
.dataTables_wrapper .dataTables_length{
  color: var(--muted) !important;
}
table.dataTable thead th{
  background: rgba(18,18,18,0.95) !important;
  border-bottom: 1px solid var(--edge) !important;
  color: var(--txt) !important;
}
table.dataTable tbody tr{
  background: rgba(10,10,10,0.6) !important;
}
table.dataTable tbody tr:hover{
  background: rgba(255,255,255,0.06) !important;
}

#watermark{
  position: fixed;
  left: 0;
  right: 0;
  bottom: 10px;
  text-align: center;
  font-size: 18px;
  letter-spacing: 0.22em;
  opacity: 0.24;
  color: #e6e6e6;
  pointer-events: none;
  user-select: none;
  z-index: 9999;
  text-transform: uppercase;
}

#topbar{
  display:flex;
  align-items:center;
  justify-content:space-between;
  padding: 10px 14px;
  margin-bottom: 12px;
  border: 1px solid var(--edge);
  border-radius: 16px;
  background: rgba(12,12,12,0.55);
  box-shadow: 0 14px 30px var(--shadow);
}
#topbar .brand{
  color: var(--txt);
  font-weight: 750;
  letter-spacing: 0.10em;
}
#topbar .sub{
  color: var(--muted);
  font-family: var(--mono);
  font-size: 12px;
  opacity: 0.95;
}
#topbar .pill{
  padding: 6px 10px;
  border-radius: 999px;
  border: 1px solid rgba(255,255,255,0.22);
  background: rgba(255,255,255,0.05);
  color: var(--txt);
  font-family: var(--mono);
  font-size: 12px;
}

.ace_editor{
  border: 1px solid rgba(58,58,58,0.95) !important;
  border-radius: 14px !important;
  box-shadow: inset 0 0 0 1px rgba(255,255,255,0.03);
}

/* Botones discretos */
#font_down, #font_up, #result_font_down, #result_font_up{
  padding: 6px 10px !important;
  min-width: 56px;
}

/* Resultado SQL: compacto por defecto */
#result table.dataTable{
  font-size: 12px;
  line-height: 1.25;
}
"

ui <- fluidPage(
  tags$head(
    tags$title("SQL Abrego"),
    tags$style(HTML(premium_css))
  ),

  div(
    id = "topbar",
    div(
      div(class = "brand", "SQL ABREGO"),
      div(class = "sub", "Elaborado por Elías Abrego (2026)")
    ),
    div(class = "pill", "DuckDB • CSV • Joins • Export")
  ),

  fluidRow(
    # LEFT
    column(
      4,
      div(
        class = "well",
        h4("Tablas y ayudas"),
        tags$p("Datos ficticios de ventas e inventario."),
        uiOutput("tables_ui"),
        tags$hr(),
        h4("Esquema"),
        DTOutput("schema"),
        tags$hr(),
        h4("Plantillas rápidas"),
        selectInput(
          "template",
          "Ejemplos",
          choices = c("Selecciona..." = "", queries)
        ),
        actionButton("load_template", "Cargar ejemplo"),
        tags$hr(),
        checkboxInput("auto_limit", "Limitar filas en vista previa", value = TRUE),
        numericInput("limit_n", "N filas (vista previa)", value = 50, min = 10, step = 10)
      )
    ),

    # RIGHT
    column(
      8,
      div(
        class = "well",

        # Editor header + zoom
        div(
          style = "display:flex; justify-content:space-between; align-items:center; margin-bottom:8px;",
          h4("Consulta SQL"),
          div(
            actionButton("font_down", "A−"),
            actionButton("font_up", "A+")
          )
        ),

        aceEditor(
          outputId = "sql",
          mode = "sql",
          theme = "tomorrow_night",
          fontSize = 13.5,
          height = "240px",
          wordWrap = FALSE,
          value = queries[[1L]]
        ),

        # Botonera pegada al editor
        div(
          style = "display:flex; gap:10px; align-items:center; margin-top:10px; flex-wrap:wrap;",
          actionButton("run_preview", "Vista previa"),
          actionButton("run_full", "Ejecutar completo"),
          downloadButton("download_csv", "Exportar resultado (CSV)")
        ),

        tags$hr(),

        # Resultado arriba + zoom del resultado
        div(
          style = "display:flex; justify-content:space-between; align-items:center;",
          h4("Vista previa / Resultado"),
          div(
            actionButton("result_font_down", "A−"),
            actionButton("result_font_up", "A+")
          )
        ),
        DTOutput("result"),

        tags$hr(),

        # Log abajo
        h4("Log"),
        verbatimTextOutput("status")
      )
    )
  ),

  tags$div(id = "watermark", "ELIAS ABREGO 2026")
)

server <- function(input, output, session) {

  con_rv <- reactiveVal(NULL)
  last_result <- reactiveVal(NULL)

  # Log
  log_text <- reactiveVal("Inicializando…")

  # Zoom editor
  font_size <- reactiveVal(13.5)

  observeEvent(input$font_up, {
    new_size <- min(font_size() + 1, 26)
    font_size(new_size)
    updateAceEditor(session, "sql", fontSize = new_size)
  })

  observeEvent(input$font_down, {
    new_size <- max(font_size() - 1, 9)
    font_size(new_size)
    updateAceEditor(session, "sql", fontSize = new_size)
  })

  # Zoom resultado
  result_font_size <- reactiveVal(12)

  observeEvent(input$result_font_up, {
    result_font_size(min(result_font_size() + 1, 18))
  })

  observeEvent(input$result_font_down, {
    result_font_size(max(result_font_size() - 1, 9))
  })

  # Arranque robusto
  observeEvent(TRUE, {
    tryCatch({
      con <- init_duckdb()
      con_rv(con)
      log_text("Listo. Motor DuckDB inicializado correctamente.")
    }, error = function(e) {
      msg <- paste0("ERROR (arranque):\n", conditionMessage(e))
      log_text(msg)
      showModal(modalDialog(
        title = "Error al iniciar (carga de datos)",
        tags$pre(style = "white-space:pre-wrap;", conditionMessage(e)),
        easyClose = TRUE,
        footer = modalButton("Cerrar")
      ))
    })
  }, once = TRUE)

  session$onSessionEnded(function() {
    con <- con_rv()
    if (!is.null(con)) {
      try(dbDisconnect(con, shutdown = TRUE), silent = TRUE)
    }
  })

  tables_r <- reactive({
    con <- con_rv()
    req(con)
    list_tables_duckdb(con)
  })

  output$tables_ui <- renderUI({
    con <- con_rv()
    if (is.null(con)) return(tags$div(style="color:#b7b7b7;", "Sin conexión (ver log)."))
    selectInput("table_sel", "Tabla", choices = tables_r(), selected = tables_r()[1])
  })

  output$schema <- renderDT({
    con <- con_rv()
    req(con, input$table_sel)
    describe_table_duckdb(con, input$table_sel)
  }, options = list(pageLength = 10, scrollX = TRUE), rownames = FALSE)

  observeEvent(input$load_template, {
    if (nzchar(input$template)) {
      updateAceEditor(session, "sql", value = input$template)
    }
  })

  run_query <- function(sql, preview = TRUE) {
    con <- con_rv()
    req(con)

    limit <- -1L
    if (preview && isTRUE(input$auto_limit)) {
      limit <- as.integer(input$limit_n)
      if (is.na(limit) || limit < 1L) stop("Indica un límite válido para la vista previa.")
    }

    started <- Sys.time()
    result <- dbSendQuery(con, sql)
    on.exit(dbClearResult(result), add = TRUE)
    data <- dbFetch(result, n = limit)
    list(df = data, elapsed = as.numeric(difftime(Sys.time(), started, units = "secs")),
         sql_used = sql)
  }

  output$status <- renderText({
    log_text()
  })

  observeEvent(input$run_preview, {
    con <- con_rv()
    if (is.null(con)) {
      log_text("ERROR: motor no disponible. Revisa el error de arranque.")
      return()
    }

    sql <- input$sql
    if (is.null(sql) || !nzchar(trimws(sql))) {
      log_text("ERROR: la consulta está vacía.")
      return()
    }

    last_result(NULL)
    res <- try(run_query(sql, preview = TRUE), silent = TRUE)
    if (inherits(res, "try-error")) {
      log_text(paste0("ERROR (vista previa):\n", as.character(res)))
      return()
    }

    last_result(res$df)
    log_text(sprintf(
      "OK (vista previa)\nFilas: %d\nTiempo: %.3f s\n\nSQL ejecutado:\n%s",
      nrow(res$df), res$elapsed, res$sql_used
    ))
  })

  observeEvent(input$run_full, {
    con <- con_rv()
    if (is.null(con)) {
      log_text("ERROR: motor no disponible. Revisa el error de arranque.")
      return()
    }

    sql <- input$sql
    if (is.null(sql) || !nzchar(trimws(sql))) {
      log_text("ERROR: la consulta está vacía.")
      return()
    }

    last_result(NULL)
    res <- try(run_query(sql, preview = FALSE), silent = TRUE)
    if (inherits(res, "try-error")) {
      log_text(paste0("ERROR (ejecución completa):\n", as.character(res)))
      return()
    }

    last_result(res$df)
    log_text(sprintf(
      "OK (completo)\nFilas: %d\nTiempo: %.3f s\n\nSQL ejecutado:\n%s",
      nrow(res$df), res$elapsed, res$sql_used
    ))
  })

  output$result <- renderDT({
    df <- last_result()
    fs <- result_font_size()

    if (is.null(df)) {
      return(datatable(
        data.frame(Mensaje = "Aún no hay resultados. Ejecuta 'Vista previa' o 'Ejecutar completo'."),
        options = list(dom = "t", paging = FALSE),
        rownames = FALSE
      ))
    }

    dt <- datatable(
      df,
      options = list(pageLength = 25, scrollX = TRUE),
      escape = TRUE,
      rownames = FALSE,
      class = "compact"
    )

    # Aplica tamaño dinámico a todas las columnas (sin romper tipos)
    formatStyle(dt, columns = names(df), fontSize = paste0(fs, "px"))
  })

  output$download_csv <- downloadHandler(
    filename = function() {
      paste0("resultado_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".csv")
    },
    content = function(file) {
      df <- last_result()
      req(df)
      write.csv(df, file, row.names = FALSE, fileEncoding = "UTF-8")
    }
  )
}

shinyApp(ui, server)
