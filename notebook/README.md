# Cuadernos Quarto (`notebook/`)

Esta carpeta reúne el cuaderno metodológico de replicación y las cinco guías técnicas de código línea a línea en Quarto (`.qmd`) bajo `metodologia/`. El informe técnico de síntesis (6 páginas) se encuentra en [`reports/informe_tecnico.pdf`](../reports/informe_tecnico.pdf).

```text
notebook/
├── README.md
└── metodologia/
    ├── 02_modelado_clustering_sentometrics.qmd       # Cuaderno metodológico integral
    ├── 02_modelado_clustering_sentometrics.html      # Versión interactiva HTML
    ├── 02_modelado_clustering_sentometrics.pdf       # Versión compilada PDF
    └── instrucciones_codigo/                         # Guías línea a línea del pipeline en R
        ├── 03_ingesta_tasas_poblacion.pdf
        ├── 04_modelo_kmeans_clusters.pdf
        ├── 05_flujo_delitos_ingesta_procesamiento.pdf
        ├── 06_flujo_noticias_scraping_procesamiento.pdf
        ├── 07_flujo_sentometrics_elasticnet_shiny.pdf
        └── qmd/                                      # Fuentes Quarto (.qmd) a doble columna
            ├── 03_ingesta_tasas_poblacion.qmd
            ├── 04_modelo_kmeans_clusters.qmd
            ├── 05_flujo_delitos_ingesta_procesamiento.qmd
            ├── 06_flujo_noticias_scraping_procesamiento.qmd
            └── 07_flujo_sentometrics_elasticnet_shiny.qmd
```

## Cuaderno metodológico integral

[`02_modelado_clustering_sentometrics.qmd`](metodologia/02_modelado_clustering_sentometrics.qmd) ([HTML](metodologia/02_modelado_clustering_sentometrics.html) | [PDF](metodologia/02_modelado_clustering_sentometrics.pdf)) documenta y replica paso a paso toda la cadena analítica sobre los datos procesados en `data/processed/` y `output/tables/`:

0. Configuración del entorno reproducible y contrato de insumos.
1. Curaduría de `SIEDCO.csv`, proyecciones demográficas SDS, Google News RSS, desambiguación geográfica y clasificación DAI (3.916 noticias totales; 975 objetivo; auditoría manual de 91,1 %).
2. Cálculo de tasas delictivas por 100.000 habitantes y efecto de población flotante (enero de 2022 a septiembre de 2026).
3. Agrupamiento territorial K-Means (`K* = 3`, silueta `0,5211`, partición `13 / 5 / 1`, cero siluetas negativas) y sensibilidad con `{recipes}`, PCA, PAM, AGNES y GMM.
4. Diagnóstico del corpus, léxicos `nrc_es` y `crimen_es` con modificadores de valencia, 36 series mensuales en `sentometrics`, `peakdocs()` y `peakdates()`.
5. Regresión Elastic Net (`BIC`, `h = 1`, `alpha* = 0,8`, `lambda* = 0,0518`, `R2 = 92,92 %`, `-19,0 %` en RMSE fuera de muestra frente a `AR(1)`) y descomposición con `attributions()`.
6. Cartografía `{sf}` por modalidad, contraste entre clústeres de sentimiento puro y hurtos (`ARI = -0,077` frente a `+0,352` en cobertura per cápita) e integración con el bundle de Shiny.
7. Auditoría de consistencia en memoria y síntesis de resultados.

### Compilación del cuaderno metodológico

```bash
quarto render notebook/metodologia/02_modelado_clustering_sentometrics.qmd --to html
quarto render notebook/metodologia/02_modelado_clustering_sentometrics.qmd --to pdf
```

## Guías de código línea a línea (`instrucciones_codigo/`)

Cada documento compila un PDF a doble columna (código numerado a la izquierda y explicación técnica a la derecha, junto con diagramas de flujo TikZ). Los bloques de código son estáticos para permitir lectura directa sin ejecutar el pipeline completo.

- [`03_ingesta_tasas_poblacion.pdf`](metodologia/instrucciones_codigo/03_ingesta_tasas_poblacion.pdf) ([`.qmd`](metodologia/instrucciones_codigo/qmd/03_ingesta_tasas_poblacion.qmd)): explica `descarga_poblacion_sds.R` y `procesamiento_poblacion.R`.
- [`04_modelo_kmeans_clusters.pdf`](metodologia/instrucciones_codigo/04_modelo_kmeans_clusters.pdf) ([`.qmd`](metodologia/instrucciones_codigo/qmd/04_modelo_kmeans_clusters.qmd)): explica `04_clustering_kmeans.R` y la sensibilidad Tidymodels.
- [`05_flujo_delitos_ingesta_procesamiento.pdf`](metodologia/instrucciones_codigo/05_flujo_delitos_ingesta_procesamiento.pdf) ([`.qmd`](metodologia/instrucciones_codigo/qmd/05_flujo_delitos_ingesta_procesamiento.qmd)): explica `descarga_delitos_sdscj.R` y `procesamiento_delitos.R`.
- [`06_flujo_noticias_scraping_procesamiento.pdf`](metodologia/instrucciones_codigo/06_flujo_noticias_scraping_procesamiento.pdf) ([`.qmd`](metodologia/instrucciones_codigo/qmd/06_flujo_noticias_scraping_procesamiento.qmd)): explica `scraping_google_news.R` y `procesamiento_noticias.R`.
- [`07_flujo_sentometrics_elasticnet_shiny.pdf`](metodologia/instrucciones_codigo/07_flujo_sentometrics_elasticnet_shiny.pdf) ([`.qmd`](metodologia/instrucciones_codigo/qmd/07_flujo_sentometrics_elasticnet_shiny.qmd)): explica `03_analisis_sentometrics.R`, `06_descriptivos_corpus.R`, `05_export_insumos_shiny.R` y `master.R`.

```bash
quarto render notebook/metodologia/instrucciones_codigo/qmd/07_flujo_sentometrics_elasticnet_shiny.qmd --to pdf
mv notebook/metodologia/instrucciones_codigo/qmd/07_flujo_sentometrics_elasticnet_shiny.pdf \
   notebook/metodologia/instrucciones_codigo/07_flujo_sentometrics_elasticnet_shiny.pdf
```

Volver al [README principal](../README.md) o al [índice de scripts](../scripts/README.md).
