# Arquitectura del sistema Bogo-Atrack

## Resumen general

Bogo-Atrack es una plataforma analítica en R compuesta por dos subsistemas desacoplados: un pipeline batch reproducible que ingesta, depura y modela datos oficiales de delitos, proyecciones demográficas y prensa digital de Bogotá (enero de 2022 a septiembre de 2026), y una aplicación web interactiva en R Shiny desplegada mediante integración continua en Posit Connect Cloud.

La decisión central de arquitectura es separar completamente el cómputo estadístico pesado del tiempo de ejecución interactivo. La aplicación web nunca consulta APIs externas, no limpia texto, no calcula matrices léxicas ni estima regresiones al abrir una sesión. Todo el procesamiento ocurre offline en `scripts/master.R` y se empaqueta en un archivo `.rds` liviano (`datos_consolidados_shiny.rds`, 0,88 MB) que se replica dentro de `app/data/` para que el despliegue en la nube sea autocontenido y arranque en menos de un segundo.

## Diagrama de arquitectura

### Pipeline offline y ciclo de ejecución Shiny

```mermaid
flowchart TD
    subgraph Ingesta["1. Ingesta (scripts/01_ingesta/)"]
        I1["descarga_delitos_sdscj.R"] --> R1["data/raw/delitos/SIEDCO.csv y GeoJSON"]
        I2["descarga_poblacion_sds.R"] --> R2["data/raw/poblacion/poblacion_localidades_raw.parquet"]
        I3["scraping_google_news.R"] --> R3["data/raw/noticias/noticias_google_news_consolidado.parquet"]
    end

    subgraph Pipeline["2. Procesamiento y modelado (scripts/master.R)"]
        R1 --> P1["procesamiento_delitos.R"]
        R2 --> P2["procesamiento_poblacion.R"]
        P1 --> P2
        R3 --> P3["procesamiento_noticias.R"]
        P2 --> M1["04_clustering_kmeans.R"]
        P2 --> M2["03_analisis_sentometrics.R"]
        P3 --> M2
        M1 --> M2
        M1 --> M3["07_clustering_sentimiento.R"]
        M2 --> M3
        M2 --> M4["06_descriptivos_corpus.R"]
        M1 & M2 & M3 & R1 --> EXP["05_export_insumos_shiny.R"]
    end

    subgraph Runtime["3. Aplicación Shiny autocontenida (app/)"]
        EXP --> B1[("data/processed/datos_consolidados_shiny.rds")]
        EXP --> B2[("app/data/datos_consolidados_shiny.rds")]
        B2 --> GL["Carga global readRDS() + stopifnot(19 localidades)"]
        GL --> PRE["Pre-cálculo global: datos_promedio_global, datos_clusters_3d, datos_silueta"]
        PRE --> UI["page_navbar 'pestanas' (6 paneles)"]
        UI --> SV["server(): reactivos con bindCache(), observers y renderers"]
    end
```

### Flujo reactivo entre vistas en `app/app.R`

```mermaid
sequenceDiagram
    participant U as Usuario
    participant Pan as Panorama (leaflet + plotly)
    participant Loc as Mi localidad (DT + plotly)
    participant Clu as Clusters 3D y siluetas

    U->>Pan: Clic en polígono (mapa_panorama_shape_click)
    Pan->>Loc: observeEvent valida localidad, actualiza input$localidad y llama nav_select()
    Loc-->>U: Muestra ficha local, puestos 1..19 y 10 noticias extremas

    U->>Clu: Clic en mapa, tarjeta, esfera scatter3d o fila DT
    Clu->>Clu: alternar_grupo_resaltado() conmuta input$grupo_resaltado
    Clu-->>U: Sincroniza mapa, tarjetas, cubo 3D (con uirevision) y tablas DT
```

### Flujo de integración y despliegue continuo (CI/CD)

```mermaid
flowchart LR
    DEV["Cambio local en app/ o scripts/"] --> PIPE["scripts/master.R sincroniza app/data/*.rds"]
    PIPE --> MAN["rsconnect::writeManifest(appDir = 'app')"]
    MAN --> PUSH["git push a origin/main (GitHub)"]
    PUSH --> CI["GitHub Actions (.github/workflows/ci.yml)<br/>Sintaxis R + integridad RDS + checksums manifest"]
    PUSH --> PCC["Posit Connect Cloud<br/>Auto-publish on push desde app/app.R"]
```

## Componentes

### Orquestador maestro

Propósito: ejecutar de forma secuencial y reproducible los siete módulos analíticos del pipeline desde una sesión limpia, aislando el entorno de cada paso mediante `local = new.env()` y validando los artefactos finales con `stopifnot()`.

Ubicación: `scripts/master.R`

Símbolos clave:
- Semilla global `20261014` y rutas relativas `here::here()`.
- Secuencia de ejecución: delitos, población, noticias, clustering de hurtos, análisis `sentometrics`, clustering de sentimiento, descriptivos del corpus y empaquetado Shiny.

Interacciones:
- Lee insumos de `data/raw/`.
- Produce tablas Parquet, artefactos `.rds`, tablas CSV en `output/tables/`, figuras PNG en `output/figures/` y el bundle autocontenido en `app/data/datos_consolidados_shiny.rds`.

### Ingesta de datos externos

Propósito: descargar y estandarizar las tres fuentes primarias fuera del ciclo rápido de `master.R`.

Ubicación: `scripts/01_ingesta/`

Módulos:
- `01_delitos/descarga_delitos_sdscj.R`: descarga microdatos `SIEDCO.csv` y polígonos `localidades_bogota_raw.geojson`.
- `02_poblacion/descarga_poblacion_sds.R`: consulta las proyecciones poblacionales de la Secretaría Distrital de Salud mediante API CKAN con respaldo directo en CSV.
- `03_noticias/scraping_google_news.R`: consulta la API histórica de Google News RSS con credenciales leídas desde `.Renviron` (`GOOGLE_NEWS_RSS_API_KEY`), filtros negativos contra homonimias y deduplicación dual por URL y titular. Sin credenciales en el entorno local, reutiliza el snapshot consolidado en `data/raw/noticias/`.

Interacciones:
- Escribe únicamente en `data/raw/`.

### Procesamiento y curaduría de datos

Propósito: transformar las fuentes crudas en paneles balanceados sobre las 19 localidades urbanas (excluyendo Sumapaz y registros sin localización) entre enero de 2022 y septiembre de 2026.

Ubicación: `scripts/02_procesamiento/`

Módulos:
- `01_delitos/procesamiento_delitos.R`: agrega `SIEDCO.csv` en una malla completa localidad por mes (`19 x 57 = 1.083` filas) para hurto a personas, residencias y motocicletas.
- `02_poblacion/procesamiento_poblacion.R`: homologa nombres y códigos de localidad, cruza población proyectada y calcula tasas mensuales por 100.000 habitantes.
- `03_noticias/procesamiento_noticias.R`: elimina HTML y ruido editorial, genera identificadores `localidad_slug` sin guiones medios para compatibilidad con `sentometrics`, clasifica las noticias según las tipologías oficiales DAI de la SDSCJ y protege la muestra estratificada de validación manual (`muestra_validacion_manual_dai.csv`).

Interacciones:
- Consume `data/raw/`.
- Produce tablas Parquet limpias en `data/processed/01_delitos/`, `02_poblacion/` y `03_noticias/`, más tablas de auditoría DAI en `output/tables/`.

### Segmentación territorial y análisis de sensibilidad

Propósito: agrupar las 19 localidades según sus tasas anuales promedio de las tres modalidades de hurto y validar estabilidad frente a escalamientos y algoritmos alternativos.

Ubicación: `scripts/04_clustering_kmeans.R` y `scripts/07_clustering_sentimiento.R`

Símbolos y salidas clave:
- `04_clustering_kmeans.R`: estandariza con Z-score, evalúa silueta e inercia en `K = 2..5`, selecciona `K* = 3` (silueta global `0,5211`, partición `13 / 5 / 1`, cero siluetas negativas) y contrasta contra `Min-Max`, escalamiento robusto, `Log+Z`, `PCA 2D`, `PAM`, `AGNES Ward.D2` y `GMM`.
- `07_clustering_sentimiento.R`: ejecuta clustering de sentimiento puro sobre las métricas documentales (`nrc_es`, `crimen_es` y `%` negativas) y evalúa independencia espacial frente a los clústeres SIEDCO con `ARI`, `NMI`, prueba exacta de Fisher y prueba de Mantel.

Interacciones:
- Consumen `panel_delitos_poblacion_mensual.parquet` y `sentometrics_pipeline.rds`.
- Producen `clusters_localidades_kmeans.parquet`, `clusters_sentimiento_kmeans.parquet`, tablas de contraste CSV y figuras `kmeans_*.png`.

### Pipeline NLP `sentometrics` y modelado Elastic Net

Propósito: calcular polaridad documental en español, agregar series temporales multidimensionales y estimar un modelo regularizado para pronosticar la tasa mensual distrital de hurtos a un mes vista (`h = 1`).

Ubicación: `scripts/03_analisis_sentometrics.R` y `scripts/06_descriptivos_corpus.R`

Componentes internos:
- Construcción de `sento_corpus` sobre las 975 noticias comparables de las tres modalidades objetivo con 6 covariables binarias (`c_centro`, `c_comercial`, `c_residencial`, `tema_hurto_personas`, `tema_hurto_residencias`, `tema_hurto_motos`).
- Construcción de `sento_lexicons` combinando `nrc_es`, el diccionario criminológico local `crimen_es` (105 términos) y una tabla de 30 modificadores de valencia (`valenceIn`, tipos `1..4`).
- Cálculo de 36 series mensuales en `sento_measures()` (`2` léxicos por `6` covariables por `3` esquemas de memoria de 6 meses: `linear`, `exponential0.5` y `beta22`).
- Calibración de `sento_model()` Elastic Net mediante BIC (`alpha* = 0,8`, `lambda* = 0,0518`, 33/36 series activas), validación iterativa fuera de muestra contra `AR(1)` (`do.iter = TRUE`, `nSample = 30`, `-19,0 %` en RMSE) y descomposición lineal con `attributions()`.

Interacciones:
- Consumen `noticias_procesadas.parquet`, `panel_delitos_poblacion_mensual.parquet` y `clusters_localidades_kmeans.parquet`.
- Producen `data/processed/sentometrics_pipeline.rds`, `data/processed/panel_consolidado_localidad_anual.parquet` y las figuras descriptivas `figura3` a `figura9`.

### Empaquetador del bundle Shiny

Propósito: consolidar todas las tablas, geometrías simplificadas y objetos precalculados en un único archivo `.rds` de arranque inmediato.

Ubicación: `scripts/05_export_insumos_shiny.R`

Operaciones principales:
- Lee `localidades_bogota_raw.geojson`, filtra las 19 localidades urbanas, proyecta a `WGS84` (`EPSG:4326`) y simplifica la topología con `sf::st_simplify()`.
- Empaqueta 14 componentes en `bundle_shiny` y guarda el archivo en `data/processed/datos_consolidados_shiny.rds`, replicándolo de inmediato en `app/data/datos_consolidados_shiny.rds`.

Interacciones:
- Recibe salidas de `03_analisis_sentometrics.R`, `04_clustering_kmeans.R`, `07_clustering_sentimiento.R` y la cartografía cruda.
- Alimenta directamente `app/app.R`.

### Aplicación web R Shiny (`Bogo-Atrack`)

Propósito: exponer los datos, mapas, clústeres, series de `sentometrics` y noticias extremas en seis pestañas interactivas con respuesta inmediata.

Ubicación: `app/app.R`

Símbolos clave:
- Capa global precalculada: `resumir_panel()`, `datos_promedio_global`, `preparar_datos_clusters_3d()`, `datos_clusters_3d`, `clasificar_silueta()`, `etiqueta_cluster_badge_html()`, `preparar_tablas_silueta()`, `datos_silueta`, `paleta_cuartiles()`, `estilo_plotly()`, `tarjeta_cifra()`, `agregar_mapa_base()` y `tema_dos_lecturas`.
- Resolución portable del bundle: lee `app/data/datos_consolidados_shiny.rds` cuando corre dentro de `app/` o en Posit Connect Cloud, con respaldo en `../data/processed/datos_consolidados_shiny.rds`.
- Grafo reactivo: `datos_panorama()`, `capa_panorama()`, `datos_prensa()` y `grafico_clusters_3d` usan `bindCache()`. En `Clusters`, `alternar_grupo_resaltado()` sincroniza de forma bidireccional el mapa Leaflet, las tarjetas HTML accesibles por teclado, el cubo 3D (`uirevision` preserva la rotación de cámara) y las tablas `DT` de siluetas.
- Seguridad de renderizado: todos los textos provenientes de noticias externas y etiquetas HTML en tablas `DT` se escapan mediante `htmltools::htmlEscape()`, validando esquemas `http://` o `https://` y añadiendo `rel="noopener noreferrer"` en enlaces externos.

## Flujo de datos

1. Los datos crudos en `data/raw/` ingresan a los tres módulos de `scripts/02_procesamiento/`, que unifican llaves canónicas (`codigo_localidad` `"01"` a `"19"`, `localidad`, `localidad_slug`, `fecha_mes` y `año`).
2. `04_clustering_kmeans.R` clasifica las 19 localidades en tres perfiles fijos sobre las tasas anualizadas.
3. `03_analisis_sentometrics.R` cruza esos perfiles con las 975 noticias objetivo, genera las 36 series mensuales, estima Elastic Net contra la tasa mensual real de `SIEDCO.csv` y escribe `sentometrics_pipeline.rds` junto con `panel_consolidado_localidad_anual.parquet`.
4. `07_clustering_sentimiento.R` y `06_descriptivos_corpus.R` producen las tablas de contraste de sentimiento puro y los gráficos descriptivos en `output/`.
5. `05_export_insumos_shiny.R` reúne el subconjunto necesario para visualización en `datos_consolidados_shiny.rds` y actualiza la copia en `app/data/`.
6. `app/app.R` lee ese único archivo al iniciar el proceso de R y sirve las consultas de todos los usuarios desde memoria.

## Configuración y despliegue

- Raíz de proyecto: `BogoAtrack.Rproj` marca la raíz para `here::here()` en los scripts del pipeline y en los documentos Quarto.
- Variables de entorno opcionales: `GOOGLE_NEWS_RSS_API_KEY`, `GOOGLE_NEWS_CLIENT_ID` y `GOOGLE_NEWS_RSS_ENDPOINT` en `.Renviron` (excluido por `.gitignore`). Solo se requieren si se desea ejecutar una nueva descarga incremental en `scraping_google_news.R`; sin ellas el pipeline opera sobre el snapshot versionado.
- La aplicación Shiny no requiere variables de entorno ni claves API externas: los mapas base cargan teselas abiertas de OpenStreetMap estilizadas en modo oscuro por CSS.
- Despliegue continuo en Posit Connect Cloud: Connect Cloud monitorea la rama `main` de `juanjo-edm/BogoAtrack` apuntando a `app/app.R` y reconstruye el entorno R a partir de `app/manifest.json`.
- Integración continua en GitHub Actions: `.github/workflows/ci.yml` verifica en cada push y pull request la sintaxis de todos los archivos `.R`, la integridad del bundle en `app/data/datos_consolidados_shiny.rds` y la consistencia entre `app/manifest.json` y los archivos de `app/`.

## Referencias estables de código

| Componente | Archivo relativo | Símbolos clave |
| :--- | :--- | :--- |
| Orquestador | `scripts/master.R` | `source(..., local = new.env())`, `stopifnot()` |
| Ingesta delitos y cartografía | `scripts/01_ingesta/01_delitos/descarga_delitos_sdscj.R` | Descarga `SIEDCO.csv` y `localidades_bogota_raw.geojson` |
| Ingesta población | `scripts/01_ingesta/02_poblacion/descarga_poblacion_sds.R` | Consulta API CKAN SDS y respaldo CSV |
| Ingesta prensa | `scripts/01_ingesta/03_noticias/scraping_google_news.R` | `catalogo_localidades`, `headers_api_rss`, deduplicación dual |
| Procesamiento delitos | `scripts/02_procesamiento/01_delitos/procesamiento_delitos.R` | Agregación mensual `19 x 57` de `SIEDCO.csv` |
| Procesamiento población | `scripts/02_procesamiento/02_poblacion/procesamiento_poblacion.R` | Cruce demográfico y tasas por 100.000 habitantes |
| Procesamiento noticias | `scripts/02_procesamiento/03_noticias/procesamiento_noticias.R` | `localidades_canonicas`, limpieza HTML, clasificación DAI |
| Clustering de hurtos | `scripts/04_clustering_kmeans.R` | `kmeans()`, `cluster::silhouette()`, sensibilidad `{recipes}` |
| Pipeline `sentometrics` | `scripts/03_analisis_sentometrics.R` | `sento_corpus()`, `sento_lexicons()`, `sento_measures()`, `sento_model()`, `attributions()` |
| Descriptivos del corpus | `scripts/06_descriptivos_corpus.R` | `corpus_summarize()`, exportación `figura3` a `figura9` |
| Clustering de sentimiento | `scripts/07_clustering_sentimiento.R` | Contraste `ARI`, `NMI`, prueba de Fisher y Mantel |
| Empaquetador Shiny | `scripts/05_export_insumos_shiny.R` | `sf::st_simplify()`, `bundle_shiny`, sincronización `app/data/` |
| Interfaz y servidor Shiny | `app/app.R` | `resumir_panel()`, `preparar_datos_clusters_3d()`, `preparar_tablas_silueta()`, `alternar_grupo_resaltado()`, `construir_dt_silueta()`, `tema_dos_lecturas` |
| Validación CI | `.github/workflows/ci.yml` | Verificación de sintaxis R, integridad del bundle y `app/manifest.json` |

## Glosario

| Término | Definición en este repositorio |
| :--- | :--- |
| Bundle `.rds` | Lista serializada `datos_consolidados_shiny.rds` (14 componentes) que concentra paneles, geometrías `sf` y resultados S3 para arranque rápido de `app/app.R`. |
| DAI | Delitos de Alto Impacto según la taxonomía oficial de la SDSCJ; las tres modalidades centrales del proyecto son hurto a personas, hurto a residencias y hurto de motocicletas. |
| Dos lecturas | Convención visual del tablero que asigna ámbar (`#F0A43A`) a registros oficiales de SIEDCO y azul (`#79AEFF`) a métricas mediáticas de `sentometrics`. |
| `bindCache()` | Mecanismo de Shiny que almacena en caché salidas y reactivos según combinaciones de entradas (`anio`, `modalidad`, `escala_z_3d`) para evitar recálculos repetidos. |
| `uirevision` | Propiedad de `{plotly}` usada en `grafico_clusters_3d` para conservar el ángulo de cámara cuando cambian los resaltados o las etiquetas. |
| Corte `(X̄, Ȳ)` | Promedio simple distrital entre las 19 localidades para tasa de hurto y porcentaje negativo, usado como referencia dinámica de los cuatro cuadrantes en `Hurto vs. prensa`. |
| `manifest.json` | Archivo generado por `rsconnect::writeManifest()` que fija la versión de R, los paquetes y los archivos de `app/` para despliegues reproducibles en Posit Connect Cloud. |
