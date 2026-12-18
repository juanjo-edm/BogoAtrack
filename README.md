# Bogo-Atrack: hurtos denunciados y sentimiento mediático en Bogotá (2022-2026)

[![CI - Bogo-Atrack](https://github.com/juanjo-edm/BogoAtrack/actions/workflows/ci.yml/badge.svg)](https://github.com/juanjo-edm/BogoAtrack/actions/workflows/ci.yml)

**Tablero interactivo en vivo:** [Abrir Bogo-Atrack en Posit Connect Cloud](https://01a28734-cd6f-7691-0a22-205f64792bb4.share.connect.posit.cloud/)

Bogo-Atrack es un proyecto de ciencia de datos en R que contrasta los registros oficiales de hurtos con la cobertura de prensa digital en las 19 localidades urbanas de Bogotá entre enero de 2022 y septiembre de 2026 (57 meses). Combina microdatos policiales de SIEDCO (684.007 denuncias en tres modalidades patrimoniales), proyecciones demográficas de la Secretaría Distrital de Salud y un corpus de 3.916 noticias de Google News (975 filtradas exactamente a las mismas tres modalidades) para medir si las zonas con mayores tasas delictivas reciben también mayor volumen y severidad en prensa.

El repositorio incluye el pipeline reproducible de punta a punta en `scripts/`, un tablero interactivo en R Shiny en `app/` listo para despliegue continuo en Posit Connect Cloud, un informe técnico autocontenido en `reports/` y los cuadernos metodológicos de replicación en `notebook/`.

![Vista de la pestaña Panorama en Bogo-Atrack](output/figures/shiny_panorama_bogo_atrack.png)

## Hallazgos principales

El cruce entre denuncias administrativas y cobertura de prensa muestra cuatro resultados consistentes entre 2022 y septiembre de 2026 (verificados también sobre los cuatro años calendario completos 2022-2025):

| Dimensión analizada | Resultado observado | Evidencia verificable |
| :--- | :--- | :--- |
| Tasa per cápita vs. volumen bruto de prensa | Al ajustar por población, la prensa sigue la incidencia denunciada; en conteos brutos, la relación se invierte. | Correlación en tasas por 100k hab.: `r = +0,851` (`rho = +0,821`). En conteos brutos de noticias: `r = -0,147` (y `-0,421` sobre las 3.916 notas). |
| Brecha en hurto de motocicletas | Es la modalidad con menor correspondencia espacial pese a tener denuncia casi universal por requisitos de seguros y exoneración penal. | `rho = +0,415`. Cinco localidades periféricas (Kennedy, Ciudad Bolívar, Engativá, Bosa y Suba) reúnen el 58,5 % de los robos de motos (14.215 de 24.300) con baja cobertura per cápita. |
| Perfiles territoriales vs. tono de prensa | Los clústeres construidos solo con sentimiento léxico son estadísticamente independientes de los clústeres de hurtos. | K-Means hurtos (`K* = 3`, silueta `0,5211`, partición `13 / 5 / 1`) vs. sentimiento puro (`K = 3`): `ARI = -0,077`, Fisher `p = 1,000`, Mantel `r = +0,016`. Al agrupar por cobertura per cápita, sí hay convergencia (`ARI = +0,352`, `p = 0,015`). |
| Señal predictiva mensual (Elastic Net) | Las 36 series mensuales de `sentometrics` (rezago de 6 meses) anticipan la tasa distrital de SIEDCO a un mes vista (`h = 1`). | Ajuste dentro de muestra `R2 = 92,92 %` (`alpha* = 0,8`, `lambda* = 0,0518`, 33/36 series activas, `RMSE = 7,82`). Fuera de muestra (21 meses expansivos): `RMSE = 28,12` frente a `34,71` de un `AR(1)` (`-19,0 %`). |

El alcance del análisis es descriptivo y predictivo: compara registros oficiales de denuncias frente a la agenda de medios digitales, sin atribuir causalidad ni equiparar titulares de prensa con encuestas de victimización ciudadana.

## Arquitectura general

El proyecto separa el cómputo pesado (procesamiento de microdatos, clasificación de texto, clustering y estimación econométrica) de la capa interactiva. `scripts/master.R` ejecuta todo el flujo offline y serializa los resultados en un paquete compacto (`datos_consolidados_shiny.rds`, 0,88 MB) sincronizado dentro de `app/data/` para que la aplicación Shiny arranque en menos de un segundo, tanto en local como en Posit Connect Cloud.

```mermaid
flowchart LR
    A["SIEDCO.csv y GeoJSON<br/>(SDSCJ)"] & B["Proyecciones poblacionales<br/>(SDS)"] --> C["Panel mensual y tasas<br/>por 100k hab. (1.083 filas)"]
    C --> D["Clustering territorial<br/>K-Means (K* = 3)"]
    E["Google News RSS<br/>(3.916 notas / 975 objetivo)"] --> F["NLP sentometrics<br/>36 series + Elastic Net (h = 1)"]
    D --> F
    D & F --> G["Bundle Shiny (.rds)<br/>app/data/datos_consolidados_shiny.rds"]
    G --> H["Aplicación R Shiny<br/>app/app.R (6 pestañas)"]
    H --> I["Posit Connect Cloud<br/>Auto-publish desde main"]
```

La especificación completa de componentes, grafo reactivo de Shiny, flujo de datos y referencias estables de código está en [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Tablero interactivo Bogo-Atrack (`app/`)

La aplicación en [`app/app.R`](app/app.R) usa `{bslib}` (Bootstrap 5 en tema oscuro), `{leaflet}`, `{plotly}` y `{DT}` con una codificación visual consistente: ámbar (`#F0A43A`) para las denuncias oficiales de SIEDCO y azul (`#79AEFF`) para las métricas de prensa de `sentometrics`.

![Vista de la pestaña Clusters y diagnóstico de siluetas en Bogo-Atrack](output/figures/shiny_clusters_siluetas_bogo_atrack.png)

Sus seis pestañas cubren el recorrido analítico completo:

1. `Panorama`: filtros por modalidad de hurto (total, personas, residencias y motocicletas), año y capa cartográfica (denuncias frente a prensa), con cuatro tarjetas KPI, mapa coroplético interactivo y ranking Top 5 sincronizado. Hacer clic en una localidad abre su ficha.
2. `Mi localidad`: ficha individual de las 19 localidades urbanas con puesto en el ranking distrital, tasas por modalidad, evolución anual comparada contra el promedio de Bogotá, composición del tono de prensa por año y tabla con las 5 noticias más negativas y las 5 más positivas con enlaces directos.
3. `Hurto vs. prensa`: diagrama de dispersión que cruza la tasa de hurto denunciado contra el porcentaje de noticias negativas, dividido en cuatro cuadrantes alrededor de los promedios distritales dinámicos.
4. `Clusters`: mapa de los tres perfiles territoriales (`Céntrico e Institucional`, `Comercial y Automotor` y `Residencial y Periférico`), tarjetas comparativas interactivas, visualización tridimensional en tasas reales o Z-scores, tabla de siluetas `S(i)` y módulo de contraste frente a los clústeres de sentimiento puro.
5. `Sentometrics y Elastic Net`: métricas del modelo regularizado, explorador interactivo de las 36 series mensuales con detección de picos (`peakdates()`), descomposición aditiva de atribuciones (`attributions()`) por dimensión y serie de ajuste observado frente a predicho.
6. `Datos y método`: resumen de fuentes, notas sobre el corte parcial de septiembre de 2026 y población flotante, y tabla con el contrato de los dos artefactos `.rds` del pipeline.

Más detalles de uso e interacción en [`app/README.md`](app/README.md).

## Estructura del repositorio

```text
BogoAtrack/
├── BogoAtrack.Rproj                  # Proyecto de RStudio para rutas relativas
├── README.md                         # Documentación principal del repositorio
├── .gitignore                        # Exclusiones de secretos, temporales y cachés
├── .github/
│   └── workflows/
│       └── ci.yml                    # Validación continua (sintaxis R, bundle y manifest)
│
├── app/                              # Aplicación R Shiny autocontenida para Connect Cloud
│   ├── README.md                     # Guía del tablero y despliegue
│   ├── app.R                         # Interfaz y servidor Shiny (6 pestañas)
│   ├── manifest.json                 # Manifiesto de dependencias R para Posit Connect Cloud
│   └── data/
│       └── datos_consolidados_shiny.rds
│
├── scripts/                          # Pipeline modular y reproducible en R
│   ├── README.md                     # Orden de ejecución y detalle de módulos
│   ├── master.R                      # Orquestador de punta a punta
│   ├── 01_ingesta/                   # Descarga de SIEDCO, población SDS y Google News RSS
│   ├── 02_procesamiento/             # Limpieza, tasas por 100k hab., NLP y clasificación DAI
│   ├── 03_analisis_sentometrics.R    # Corpus (975 docs), 36 series, Elastic Net y atribuciones
│   ├── 04_clustering_kmeans.R        # K-Means (K* = 3) y sensibilidad Tidymodels/PAM/AGNES/GMM
│   ├── 05_export_insumos_shiny.R     # Empaquetado .rds en data/processed/ y app/data/
│   ├── 06_descriptivos_corpus.R      # Estadísticos descriptivos y figuras del corpus
│   └── 07_clustering_sentimiento.R   # Clustering de sentimiento puro y contraste ARI/Fisher/Mantel
│
├── data/                             # Datos crudos y procesados versionados
│   ├── README.md                     # Fuentes oficiales y organización
│   ├── raw/                          # SIEDCO.csv, GeoJSON, población SDS y noticias RSS
│   └── processed/                    # Paneles Parquet y 2 artefactos .rds consolidados
│
├── docs/                             # Documentación técnica y metodológica
│   ├── README.md                     # Índice de documentación
│   ├── ARCHITECTURE.md               # Arquitectura del pipeline, Shiny y CD
│   ├── metodologia.md                # Diseño metodológico y controles de robustez
│   ├── diccionario_datos/            # Esquemas, llaves PK/FK y linaje en 4 capas
│   ├── guias/                        # Estándares de programación y estilo en R
│   └── sentometrics/                 # Referencia técnica, paper JSS y manual CRAN
│
├── reports/                          # Informe técnico autocontenido (Quarto)
│   ├── README.md
│   ├── informe_tecnico.qmd
│   └── informe_tecnico.pdf
│
├── notebook/                         # Cuadernos metodológicos y guías de código en Quarto
│   ├── README.md
│   └── metodologia/
│       ├── 02_modelado_clustering_sentometrics.{qmd,html,pdf}
│       └── instrucciones_codigo/     # Guías línea a línea (03 a 07) en PDF y QMD
│
└── output/                           # Salidas analíticas reproducibles
    ├── tables/                       # 11 tablas CSV de perfiles, sensibilidad y auditoría
    └── figures/                      # 17 figuras PNG exploratorias, mapas y capturas Shiny
```

## Guía de documentación

| Si necesitas consultar... | Documento |
| :--- | :--- |
| Arquitectura técnica, flujo de datos y grafo reactivo | [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) |
| Diseño metodológico, hipótesis y controles de robustez | [`docs/metodologia.md`](docs/metodologia.md) |
| Esquema campo a campo, llaves y diagrama ER | [`docs/diccionario_datos/README.md`](docs/diccionario_datos/README.md) |
| Catálogo técnico de `sentometrics` y referencias | [`docs/sentometrics/README.md`](docs/sentometrics/README.md) |
| Estándares de código y estilo en R | [`docs/guias/estandares_programacion.md`](docs/guias/estandares_programacion.md) |
| Detalle del pipeline de scripts en R | [`scripts/README.md`](scripts/README.md) |
| Informe técnico de síntesis (6 páginas) | [`reports/informe_tecnico.pdf`](reports/informe_tecnico.pdf) |
| Cuaderno de replicación paso a paso y guías de código | [`notebook/README.md`](notebook/README.md) |
| Documentación de la aplicación Shiny y despliegue | [`app/README.md`](app/README.md) |

## Inicio rápido en local

### Requisitos

- R 4.4 o superior (probado en R 4.4.3).
- Quarto CLI (solo necesario si quieres recompilar los informes en `reports/` o `notebook/`).
- Paquetes de R utilizados por el pipeline y la aplicación:

```r
paquetes <- c(
  "here", "conflicted", "arrow", "readr", "dplyr", "tidyr", "stringr",
  "stringi", "data.table", "ggplot2", "ggrepel", "patchwork", "plotly",
  "sentometrics", "syuzhet", "glmnet", "cluster", "tidymodels", "mclust",
  "sf", "shiny", "bslib", "DT", "leaflet", "htmltools", "httr",
  "jsonlite", "rvest", "xml2", "glue", "lubridate", "scales", "knitr",
  "rsconnect"
)
install.packages(setdiff(paquetes, rownames(installed.packages())))
```

### Ejecutar el tablero Shiny

Si solo quieres lanzar la aplicación con el bundle ya incluido en el repositorio:

```r
shiny::runApp("app")
```

### Reproducir todo el pipeline desde los datos crudos

Abre [`BogoAtrack.Rproj`](BogoAtrack.Rproj) en RStudio (o ubica tu terminal en la raíz del repositorio) y ejecuta:

```r
source(here::here("scripts", "master.R"))
```

Esto regenera todas las tablas de `data/processed/` y `output/tables/`, las figuras de `output/figures/`, el artefacto `sentometrics_pipeline.rds` y el paquete `datos_consolidados_shiny.rds` tanto en `data/processed/` como en `app/data/`.

Para recompilar el informe técnico o el cuaderno metodológico:

```bash
quarto render reports/informe_tecnico.qmd --to pdf
quarto render notebook/metodologia/02_modelado_clustering_sentometrics.qmd --to html
quarto render notebook/metodologia/02_modelado_clustering_sentometrics.qmd --to pdf
```

## Despliegue continuo en Posit Connect Cloud

La carpeta `app/` está estructurada como unidad autocontenida para despliegue continuo Git-backed en Posit Connect Cloud (`connect.posit.cloud`):

1. `app/app.R` carga directamente `app/data/datos_consolidados_shiny.rds` (actualizado automáticamente por `scripts/05_export_insumos_shiny.R`).
2. `app/manifest.json` fija las versiones exactas de R y de todos los paquetes de la app para que Connect Cloud reconstruya el entorno sin ambigüedades.
3. En GitHub Actions, [`.github/workflows/ci.yml`](.github/workflows/ci.yml) valida en cada `push` y `pull_request` la sintaxis de todos los scripts y de `app/app.R`, la integridad estructural del bundle `.rds` y la sincronía de hashes SHA-1/MD5 entre los archivos de `app/` y `app/manifest.json`.

Cuando actualices el código de `app/app.R` o regeneres el bundle de datos, actualiza el manifiesto antes de hacer `push` a `main`:

```r
rsconnect::writeManifest(
  appDir = "app",
  appFiles = c("app.R", "data/datos_consolidados_shiny.rds")
)
```

Con la opción **Automatically publish on push** activa en Posit Connect Cloud (apuntando a `juanjo-edm/BogoAtrack`, rama `main` y archivo primario `app/app.R`), cada push a `main` actualiza automáticamente el tablero publicado en [https://01a28734-cd6f-7691-0a22-205f64792bb4.share.connect.posit.cloud/](https://01a28734-cd6f-7691-0a22-205f64792bb4.share.connect.posit.cloud/).

## Limitaciones y alcance de los datos

- El corte de 2026 cubre nueve meses (enero a septiembre). Las comparaciones transversales incluyen un control sobre los cuatro años completos (2022-2025) y el modelo temporal opera en frecuencia mensual homogénea.
- Las tasas por 100.000 habitantes usan población residente proyectada por la SDS. Las localidades céntricas y comerciales con alta población flotante (Los Mártires, La Candelaria, Santa Fe y Chapinero) presentan tasas estructuralmente mayores porque el numerador registra hechos contra visitantes diarios que no figuran en el denominador residencial.
- Sumapaz (código 20, zona rural con menos del 0,05 % de la población distrital y sin cobertura periodística urbana continua) y los registros sin localización (código 99) se excluyen de todo el análisis urbano.
