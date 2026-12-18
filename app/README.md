# Aplicación interactiva R Shiny (`app/`): Bogo-Atrack

**Versión publicada en vivo:** [https://01a28734-cd6f-7691-0a22-205f64792bb4.share.connect.posit.cloud/](https://01a28734-cd6f-7691-0a22-205f64792bb4.share.connect.posit.cloud/)

Bogo-Atrack es el tablero interactivo del observatorio de hurto y sentimiento mediático en Bogotá (enero de 2022 a septiembre de 2026). Está construido en R Shiny con `{bslib}` (Bootstrap 5 en tema oscuro `#0E1116`), `{leaflet}` (teselas abiertas de OpenStreetMap con filtro CSS oscuro, sin llave API), `{plotly}` y `{DT}`.

La interfaz organiza toda la lectura en dos colores:

- Ámbar (`#F0A43A`): denuncias oficiales registradas en SIEDCO / SDSCJ, expresadas en tasas por 100.000 habitantes residentes (SDS).
- Azul (`#79AEFF`): cobertura y polaridad de la prensa digital calculadas con `sentometrics`.

## Estructura autocontenida

```text
app/
├── README.md                                 # Esta guía
├── app.R                                     # Interfaz y lógica reactiva (6 pestañas)
├── manifest.json                             # Manifiesto de dependencias para Posit Connect Cloud
└── data/
    └── datos_consolidados_shiny.rds          # Bundle precalculado (0,88 MB)
```

## Arquitectura de datos

La aplicación no realiza scraping, no recalcula matrices léxicas ni estima modelos al abrirse. Lee una sola vez al iniciar el archivo `app/data/datos_consolidados_shiny.rds` (con respaldo automático en `../data/processed/datos_consolidados_shiny.rds` si se ejecuta en local), precalcula estructuras globales inmutables (`datos_promedio_global`, `datos_clusters_3d`, `datos_silueta`) y almacena las vistas filtradas con `bindCache()`.

El script [`scripts/05_export_insumos_shiny.R`](../scripts/05_export_insumos_shiny.R) actualiza simultáneamente la copia en `data/processed/` y la copia desplegable en `app/data/` cada vez que corre `scripts/master.R`.

## Las 6 pestañas del tablero

1. `Panorama`: filtros por modalidad de hurto (total, personas, residencias y motocicletas), año (promedio 2022-2026 o año individual) y capa cartográfica (denuncias frente a prensa). Al seleccionar una modalidad distinta de total, las métricas de prensa se recalculan dinámicamente para esa modalidad. Incluye 4 tarjetas KPI, mapa `{leaflet}` (hacer clic en una localidad navega a su ficha) y ranking Top 5 sincronizado con la paleta activa.
2. `Mi localidad`: ficha individual de las 19 localidades urbanas con puesto en el ranking distrital, 4 tarjetas KPI por modalidad, evolución anual comparada frente al promedio de Bogotá, composición anual del tono de prensa y tabla `{DT}` con las 5 noticias más negativas y las 5 más positivas con enlaces seguros (`rel="noopener noreferrer"`).
3. `Hurto vs. prensa`: gráfico de dispersión `{plotly}` que cruza la tasa de hurto denunciado por modalidad en el eje X contra el porcentaje de noticias negativas en el eje Y, dividido en cuatro cuadrantes alrededor de los promedios distritales dinámicos y con ficha interactiva al hacer clic en cada burbuja.
4. `Clusters`: mapa `{leaflet}` y tarjetas comparativas accesibles por teclado para los tres perfiles K-Means (`Céntrico e Institucional`, `Comercial y Automotor` y `Residencial y Periférico`), cubo 3D interactivo (`scatter3d` con alternancia entre tasas reales y Z-scores conservando cámara mediante `uirevision`), tablas `{DT}` de coeficientes de silueta `S(i)` y módulo de contraste frente a los clústeres de sentimiento puro (mapa, matriz 3 x 3 y pruebas `ARI`, Fisher y Mantel).
5. `Sentometrics y Elastic Net`: métricas del modelo regularizado (`BIC`, `h = 1`, `R2` dentro de muestra y validación fuera de muestra frente a `AR(1)`), explorador de las 36 series mensuales con marcas de `peakdates()`, descomposición aditiva de `attributions()` por dimensión, ajuste observado frente a predicho y ranking de los 10 coeficientes de mayor magnitud.
6. `Datos y método`: resumen de fuentes oficiales, notas sobre el corte a septiembre de 2026 y población flotante, y tabla con el contrato de los dos archivos `.rds` del pipeline.

## Ejecución local

Desde la raíz del repositorio (con [`BogoAtrack.Rproj`](../BogoAtrack.Rproj) abierto):

```r
# Opcional: regenerar datos y sincronizar app/data/datos_consolidados_shiny.rds
source(here::here("scripts", "master.R"))

# Lanzar la aplicación en local
shiny::runApp("app")
```

## Despliegue continuo en Posit Connect Cloud

La carpeta `app/` está lista para despliegue Git-backed en Posit Connect Cloud (`connect.posit.cloud`):

1. En Posit Connect Cloud, selecciona **Publish** y luego **Shiny**.
2. Elige el repositorio `juanjo-edm/BogoAtrack`, rama `main` y archivo primario `app/app.R`.
3. Mantén activada la opción **Automatically publish on push**.

Si modificas dependencias en `app/app.R` o regeneras `app/data/datos_consolidados_shiny.rds`, vuelve a generar el manifiesto antes de hacer `push`:

```r
rsconnect::writeManifest(
  appDir = "app",
  appFiles = c("app.R", "data/datos_consolidados_shiny.rds")
)
```

El workflow [`.github/workflows/ci.yml`](../.github/workflows/ci.yml) verifica en cada push que el manifiesto esté sincronizado con los archivos reales de `app/`.
