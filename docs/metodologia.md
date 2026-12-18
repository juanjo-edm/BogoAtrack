# Diseño metodológico

Este documento describe la pregunta de investigación, las fuentes de datos, la estrategia de identificación descriptiva y los controles de robustez implementados en Bogo-Atrack para el periodo enero de 2022 a septiembre de 2026 en Bogotá D.C.

## 1. Pregunta e hipótesis

La pregunta central es si las localidades urbanas de Bogotá con mayores tasas de hurto denunciado registran también mayor frecuencia y mayor negatividad en las noticias digitales sobre inseguridad.

Se evalúa la hipótesis descriptiva de que la incidencia delictiva oficial (hurtos a personas, residencias y motocicletas por cada 100.000 habitantes) se asocia positivamente con la cobertura per cápita y con una polaridad más severa en prensa, con posibles asimetrías entre el centro comercial y las periferias más pobladas. El estudio mide correspondencia informativa y capacidad predictiva adelantada; no estima relaciones causales sobre reputación barrial ni sustituye encuestas de victimización.

## 2. Motivación económica

Hogares, trabajadores y comerciantes suelen actualizar sus expectativas de riesgo a partir de medios locales más que consultando microdatos policiales. La literatura económica sobre crimen urbano identifica tres canales relevantes cuando la cobertura mediática diverge de la incidencia registrada:

1. Expectativas y costos privados de protección: una mayor exposición a noticias de crimen eleva la percepción de riesgo incluso con tasas constantes, induciendo gasto privado en seguridad y ajustes de horarios (Mastrorocco y Minale, 2018).
2. Precios del suelo e inversión local: los delitos contra la propiedad y las señales visibles de inseguridad se capitalizan negativamente en el valor inmobiliario (Gibbons, 2004).
3. Asignación de seguridad pública: el delito en Bogotá se concentra en pocos segmentos viales y enfrenta restricciones presupuestales de patrullaje (Mejía, Ortega y Ortiz, 2015; Blattman et al., 2021), por lo que distinguir entre incidencia denunciada y notoriedad en prensa ayuda a leer mejor las presiones sobre la agenda pública.

Siguiendo a Restrepo y Moreno (2007), el foco recae en hurtos patrimoniales cotidianos porque explican una proporción mayor del temor urbano en Bogotá que el homicidio.

## 3. Alcance geográfico y temporal

El panel abarca las 19 localidades urbanas de Bogotá D.C. entre enero de 2022 y septiembre de 2026 (57 meses). Se excluyen los registros sin geocodificación (código 99) y la localidad rural de Sumapaz (código 20) por tres razones:

- Sumapaz tiene alrededor de 3.800 habitantes dispersos en área de páramo (menos del 0,05 % de Bogotá), lo que hace que eventos aislados disparen artificialmente las tasas por 100.000 habitantes y distorsionen el escalamiento Z-score.
- No cuenta con cobertura periodística urbana continua, lo que generaría celdas vacías en las series mensuales de `sentometrics`.
- La literatura empírica de seguridad urbana en Bogotá concentra el análisis en el perímetro urbano.

Como 2026 tiene corte parcial a septiembre (nueve meses), el modelo temporal opera en frecuencia mensual homogénea y todas las comparaciones espaciales se replican sobre los cuatro años calendario completos (2022-2025) como control de sensibilidad.

## 4. Fuentes de datos y depuración

| Fuente | Contenido | Granularidad | Uso en el pipeline |
| :--- | :--- | :--- | :--- |
| SDSCJ / SIEDCO (`SIEDCO.csv`) | 376.185 filas de microdatos delictivos; 684.007 hurtos en las 3 modalidades objetivo (627.299 personas, 32.408 residencias, 24.300 motos) | Localidad x mes (`1.083` filas balanceadas) | Numerador de tasas delictivas y variable dependiente mensual en Elastic Net |
| Secretaría Distrital de Salud (SDS) | Proyecciones demográficas 2005-2035 (`131.502` filas desagregadas) | Localidad x año | Denominador de tasas por 100.000 habitantes |
| Google News RSS API | 5.415 consultas booleanas paginadas (19 localidades x 57 meses x 5 familias DAI), con operadores de exclusión contra homonimias y deduplicación dual | Artículo único (`3.916` notas totales; `975` objetivo en las 3 modalidades) | Corpus textual para `sentometrics` y métricas de cobertura |
| Cartografía oficial SDSCJ (`GeoJSON`) | Polígonos oficiales de localidades transformados a `WGS84` (`EPSG:4326`) | 19 localidades urbanas | Cartografía estática y capas interactivas `{leaflet}` |

Sobre el corpus de 3.916 artículos se aplicó limpieza de HTML y metadatos, verificación de hitos barriales (`confianza_geografica = "Alta"` en 532 notas totales y 129 objetivo) y clasificación jerárquica en tipologías DAI de la SDSCJ. Una auditoría manual estratificada de 195 artículos (13 clases por 15 noticias) obtuvo 77,4 % de precisión global y 91,1 % sobre las tres modalidades objetivo, definiendo el corpus analítico comparable de 975 notas (750 de personas, 141 de residencias y 84 de motocicletas).

## 5. Estrategia empírica

### Segmentación territorial K-Means

Las 19 localidades se agrupan a partir de sus promedios anuales estandarizados (Z-score) en las tres modalidades de hurto, omitiendo la tasa total para evitar colinealidad exacta. Se utilizan tasas anuales promedio porque el perfil territorial ingresa como covariable estructural fija en `sentometrics`, evitando cambios espurios de clúster mes a mes causados por ceros mensuales en motos y residencias.

Al evaluar `K = 2..5` con 50 arranques aleatorios, `K* = 3` maximiza la silueta global (`0,5211`), elimina siluetas negativas y reduce la inercia en 41,0 % respecto a `K = 2`. La partición resultante (`13` Residencial y Periférico, `5` Céntrico e Institucional y `1` Comercial y Automotor: Los Mártires) se mantiene exacta (`ARI = 1,0000`) al excluir 2022 o 2026 y al replicarla con escalamiento `Min-Max`, `PCA 2D` y clustering jerárquico `AGNES Ward.D2`.

### Análisis de sentimiento (`sentometrics`) y modelo Elastic Net

Con las 975 noticias objetivo se construye un objeto `sento_corpus` dotado de seis covariables binarias (tres perfiles territoriales y tres modalidades de hurto). La polaridad documental se calcula bajo `proportionalPol` combinando:

- `nrc_es`: diccionario general de polaridad en español (Mohammad y Turney, 2013).
- `crimen_es`: diccionario local de 105 términos de seguridad y crónica policial colombiana (por ejemplo, *fleteo*, *cosquilleo*, *halado*, *atraco*, *captura*, *desarticulación*).
- `valenceIn`: 30 modificadores contextuales en cuatro categorías (negadores, amplificadores, atenuadores y adversativos).

Las puntuaciones guardan consistencia con una ponderación alternativa `TF-IDF` (`r = 0,6601`). Con `sento_measures()` se agregan 36 series mensuales (`2` léxicos por `6` covariables por `3` esquemas de memoria de `lag = 6` meses: lineal, exponencial con `alpha = 0,5` y `Beta(2, 2)`), manteniendo el número de predictores (`M = 36`) por debajo de los meses efectivos (`N = 51`).

Sobre esas 36 series se estima una regresión penalizada Elastic Net en `sento_model()` calibrada por BIC para pronosticar la tasa mensual distrital de SIEDCO a un mes vista (`h = 1`). Además, una validación iterativa con ventana expansiva (`do.iter = TRUE`, muestra inicial de 30 meses y 21 pronósticos fuera de muestra) compara el RMSE contra un modelo autorregresivo `AR(1)`.

### Control de subregistro y contraste de sentimiento puro

El hurto a personas presenta alto subregistro en eventos de baja cuantía, mientras que el hurto de motocicletas tiene denuncia casi universal por requisitos de aseguradoras y exoneración de responsabilidad penal y civil. Comparar ambas modalidades permite evaluar si la brecha espacial de cobertura persiste cuando el subregistro es mínimo.

En paralelo, `scripts/07_clustering_sentimiento.R` agrupa las 19 localidades usando únicamente métricas de sentimiento puro (`nrc_es`, `crimen_es` y porcentaje de notas negativas en Z-score) y compara esa partición contra los clústeres de hurtos mediante `ARI`, `NMI`, prueba exacta de Fisher y test de Mantel con 9.999 permutaciones.

## 6. Referencias principales

- Ardia, D., Bluteau, K., Borms, S., y Boudt, K. (2021). The R package sentometrics to compute, aggregate and predict with textual sentiment. *Journal of Statistical Software*, 99(2), 1-40.
- Blattman, C., Green, D. P., Ortega, D., y Tobón, S. (2021). Place-based interventions at scale: The direct and spillover effects of policing and city services on crime. *Journal of the European Economic Association*, 19(4), 2022-2051.
- Gibbons, S. (2004). The costs of urban property crime. *The Economic Journal*, 114(499), F441-F463.
- Mastrorocco, N., y Minale, L. (2018). News media and crime perceptions: Evidence from a natural experiment. *Journal of Public Economics*, 165, 230-255.
- Mejía, D., Ortega, D., y Ortiz, K. (2015). *Un análisis de la criminalidad urbana en Colombia*. CAF y CEDE.
- Mohammad, S. M., y Turney, P. D. (2013). Crowdsourcing a word-emotion association lexicon. *Computational Intelligence*, 29(3), 436-465.
- ProBogotá Región y Secretaría Distrital de Movilidad (2023). *Encuesta de Movilidad de Bogotá-Región 2023*.
- Restrepo, E. M., y Moreno, A. J. (2007). Bogotá: ¿más crimen?, ¿más miedo? *Desarrollo y Sociedad*, (59), 165-214.
