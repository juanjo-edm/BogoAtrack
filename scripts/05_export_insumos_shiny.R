# ==============================================================================
# PROYECTO: Bogo-Atrack | Hurtos y Sentimiento Mediático en Bogotá (2022-2026)
# SCRIPT: scripts/05_export_insumos_shiny.R
# ROL: Consolidación y empaquetado de insumos para la aplicación R Shiny
# PRODUCE: data/processed/datos_consolidados_shiny.rds
#          app/data/datos_consolidados_shiny.rds (copia autocontenida para despliegue)
# ==============================================================================

# 1. Configuración y Dependencias ----

## 1.1 Opciones globales y semilla ----
options(scipen = 999, arrow.use_altrep = FALSE)
set.seed(20261014)

## 1.2 Carga de librerías ----
library(here)
library(conflicted)
library(arrow)
library(readr)
library(dplyr)
library(tidyr)
library(sf)
library(sentometrics)

## 1.3 Resolución explícita de conflictos ({conflicted}) ----
conflict_prefer("filter", "dplyr", quiet = TRUE)
conflict_prefer("lag",    "dplyr", quiet = TRUE)
conflict_prefer("select", "dplyr", quiet = TRUE)

## 1.4 Definición de rutas relativas ({here}) ----
ruta_datos_clean <- here::here("data", "processed")

# 2. Cruce y Armonización de Paneles Territoriales y K-Means ----

## 2.1 Carga del panel consolidado anual (delitos + población + sentimiento) ----
archivo_panel <- file.path(ruta_datos_clean, "panel_consolidado_localidad_anual.parquet")
panel_consolidado <- arrow::read_parquet(archivo_panel)

## 2.2 Fusión con asignaciones de clústeres K-Means ----
archivo_clusters <- file.path(ruta_datos_clean, "clusters_localidades_kmeans.parquet")
df_clusters <- arrow::read_parquet(archivo_clusters)

panel_con_clusters <- panel_consolidado |>
  select(-any_of(c("cluster_id", "cluster_nombre", "perfil_seguridad", "silueta_localidad"))) |>
  left_join(
    df_clusters |>
      select(codigo_localidad, cluster_id, cluster_nombre, perfil_seguridad, silueta_localidad),
    by = "codigo_localidad"
  )

# 3. Integración con Cartografía Vectorial (WGS84 para Leaflet) ----

## 3.1 Carga, homologación y transformación CRS de polígonos ----
archivo_geo <- here::here("data", "raw", "delitos", "localidades_bogota_raw.geojson")
if (file.exists(archivo_geo)) {
  geo_sf <- sf::st_read(archivo_geo, quiet = TRUE) |>
    filter(!CMIULOCAL %in% c("20", "99")) |>
    transmute(
      codigo_localidad = sprintf("%02d", as.integer(CMIULOCAL)),
      nombre_oficial   = CMNOMLOCAL
    ) |>
    sf::st_transform(crs = 4326)

  geo_simplificada <- sf::st_simplify(
    geo_sf,
    dTolerance       = 0.0005,
    preserveTopology = TRUE
  ) |>
    left_join(df_clusters, by = "codigo_localidad")
} else {
  geo_simplificada <- NULL
}

# 4. Carga del Artefacto Consolidado S3 de Sentometrics ----

archivo_pipeline <- file.path(ruta_datos_clean, "sentometrics_pipeline.rds")
if (!file.exists(archivo_pipeline)) {
  stop("No se encontró '", archivo_pipeline, "'. Ejecute primero scripts/03_analisis_sentometrics.R")
}
pipeline_sento    <- readRDS(archivo_pipeline)
corpus_sento      <- pipeline_sento$corpus_sento
lexicons_es       <- pipeline_sento$lexicons_es
sentiment_scores  <- pipeline_sento$sentiment_scores
peak_docs_obj     <- pipeline_sento$peak_docs
measures_long_obj <- pipeline_sento$measures_long
global_index_obj  <- pipeline_sento$global_index
attributions_obj  <- pipeline_sento$attributions

## 4.1 Estadísticos de evolución del corpus (corpus_summarize) ----
resumen_corpus_mes  <- suppressWarnings(sentometrics::corpus_summarize(corpus_sento, by = "month"))
resumen_corpus_anio <- suppressWarnings(sentometrics::corpus_summarize(corpus_sento, by = "year"))

## 4.2 Resumen de léxicos y modificadores de valencia ----
lexicos_info <- list(
  nrc_es             = as_tibble(lexicons_es$nrc_es),
  crimen_es          = as_tibble(lexicons_es$crimen_es),
  valence_shifters   = as_tibble(attr(lexicons_es, "valence_table_full")),
  comparacion_metodo = attr(sentiment_scores, "comparacion_metodologica")
)

## 4.3 Carga del clustering territorial de sentimiento y contraste vs. hurtos ----
archivo_sent_clusters <- file.path(ruta_datos_clean, "clusters_sentimiento_kmeans.parquet")
archivo_tab_contraste <- here::here("output", "tables", "tabla_contraste_clusters_hurto_sentimiento.csv")
archivo_tab_conting   <- here::here("output", "tables", "tabla_contingencia_hurto_vs_sentimiento.csv")

if (!file.exists(archivo_sent_clusters)) {
  stop("No se encontró '", archivo_sent_clusters, "'. Ejecute primero scripts/07_clustering_sentimiento.R")
}

clusters_sentimiento_obj <- list(
  perfiles     = arrow::read_parquet(archivo_sent_clusters),
  contraste    = readr::read_csv(archivo_tab_contraste, show_col_types = FALSE),
  contingencia = readr::read_csv(archivo_tab_conting, show_col_types = FALSE)
)

# 5. Empaquetado y Serialización del Bundle Consolidado ----

# Materializa cualquier vector ALTREP/ALTVEC (p. ej. de {arrow}) a vectores base R
# puros para que app/app.R lea el .rds en entornos sin {arrow} (Posit Connect Cloud).
materializar_base_r <- function(x) {
  if (inherits(x, "sfc") || inherits(x, "sfg")) {
    return(x)
  }
  if (is.data.frame(x)) {
    for (nm in names(x)) {
      x[[nm]] <- materializar_base_r(x[[nm]])
    }
    return(x)
  }
  if (is.list(x)) {
    return(lapply(x, materializar_base_r))
  }
  if (is.atomic(x) && !is.null(x) && length(x) > 0L) {
    copia <- vector(typeof(x), length(x))
    copia[] <- unclass(x)
    attributes(copia) <- attributes(x)
    return(copia)
  }
  x
}

bundle_shiny <- materializar_base_r(list(
  panel_localidades    = panel_con_clusters,
  clusters_perfiles    = df_clusters,
  clusters_sentimiento = clusters_sentimiento_obj,
  geometrias           = geo_simplificada,
  corpus_stats_mes     = as_tibble(resumen_corpus_mes$stats),
  corpus_stats_anio    = as_tibble(resumen_corpus_anio$stats),
  lexicos_info         = lexicos_info,
  peak_docs            = peak_docs_obj,
  measures_long        = as_tibble(measures_long_obj$long),
  global_index         = global_index_obj,
  attributions         = list(
    attr_long_raw   = as_tibble(attributions_obj$attr_long_raw),
    attr_long_norm  = as_tibble(attributions_obj$attr_long_norm),
    ajuste_temporal = attributions_obj$ajuste_temporal,
    coeficientes    = attributions_obj$coeficientes,
    metricas_modelo = attributions_obj$metricas_modelo
  ),
  meta_pipeline        = pipeline_sento$meta,
  fecha_generacion     = Sys.time(),
  horizonte            = "2022-2026"
))

archivo_bundle_rds <- file.path(ruta_datos_clean, "datos_consolidados_shiny.rds")
saveRDS(bundle_shiny, archivo_bundle_rds)

# Auditoría de portabilidad: garantiza cero descriptores ALTREP de {arrow} en el .rds
bytes_gz <- readBin(archivo_bundle_rds, "raw", n = file.info(archivo_bundle_rds)$size)
bytes_un <- memDecompress(bytes_gz, type = "gzip")
ascii_rds <- rawToChar(bytes_un[bytes_un >= as.raw(32) & bytes_un <= as.raw(126)])
stopifnot(!grepl("arrow::", ascii_rds, fixed = TRUE))

# Copia sincronizada dentro de app/data/ para despliegues autocontenidos (Posit Connect Cloud)
ruta_app_data <- here::here("app", "data")
if (!dir.exists(ruta_app_data)) {
  dir.create(ruta_app_data, recursive = TRUE, showWarnings = FALSE)
}
archivo_bundle_app <- file.path(ruta_app_data, "datos_consolidados_shiny.rds")
ok_copia <- file.copy(archivo_bundle_rds, archivo_bundle_app, overwrite = TRUE)
stopifnot(ok_copia, file.exists(archivo_bundle_app))

tamanio_mb <- round(file.info(archivo_bundle_rds)$size / (1024^2), 2)
message(
  "✔ Bundle de insumos para Shiny exportado exitosamente en: ",
  archivo_bundle_rds,
  " y sincronizado en ",
  archivo_bundle_app,
  " (",
  tamanio_mb,
  " MB)"
)
