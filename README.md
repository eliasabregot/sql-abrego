# SQL Abrego

Laboratorio local para practicar SQL con archivos CSV. Abre la aplicación, elige una consulta de ejemplo y edítala en el navegador. R y Shiny sirven la interfaz, y DuckDB ejecuta las consultas en memoria.

## Ejecutar en local

Abre R en la carpeta que contiene `app.R`. Instala los paquetes una vez:

```r
install.packages(c("shiny", "DBI", "duckdb", "DT", "shinyAce"))
```

Inicia la aplicación:

```r
shiny::runApp(".", launch.browser = TRUE)
```

## Probar las consultas

| Ejemplo | Qué hace | Resultado esperado |
| --- | --- | --- |
| Primer JOIN | Relaciona ventas, tiendas y productos y calcula el importe de cada venta. | 12 filas |
| Ventas por tienda | Agrupa las unidades vendidas y el importe por tienda. | 3 filas |
| Productos sin inventario | Identifica qué tienda tenía cero existencias de cada producto en la fecha del corte. | 3 filas |

Selecciona una plantilla y pulsa **Cargar ejemplo**. **Vista previa** trae hasta 50 filas por defecto. **Ejecutar completo** devuelve el resultado completo. **Exportar resultado (CSV)** guarda el resultado que se muestra en pantalla. El registro indica el tiempo de ejecución y el SQL utilizado.

## Consultar otros CSV

Coloca tus archivos CSV en `data/` y reinicia la app. Usa UTF-8, comas como separador y encabezados en la primera fila. Cada archivo se convierte en una tabla con el nombre del archivo sin `.csv`. Si el nombre contiene espacios, ponlo entre comillas dobles en SQL.

Los cuatro CSV incluidos son ficticios. Los ejemplos usan `tienda_id`, `producto_id` y `fecha` para unir o describir los datos. Si sustituyes los archivos por otros con columnas distintas, ajusta las consultas de ejemplo a sus nombres.

La base DuckDB se crea en memoria para cada sesión. Las consultas de la sesión tienen deshabilitado el acceso directo a archivos externos. Los cambios hechos mediante SQL se pierden al cerrar la sesión.

## Autor

Elías Ábrego. Esta edición adapta la versión original de marzo de 2026 con un conjunto de datos de práctica independiente.
