# Documentación técnica

Esta carpeta reúne la documentación de arquitectura, metodología, diccionario de datos, guías de estilo en R y material de referencia de `sentometrics` del proyecto Bogo-Atrack.

```text
docs/
├── README.md                                 # Índice de documentación
├── ARCHITECTURE.md                           # Arquitectura del pipeline, app Shiny y CI/CD
├── metodologia.md                            # Pregunta, fuentes, estrategia empírica y referencias
├── diccionario_datos/                        # Esquema campo a campo, llaves PK/FK y linaje
│   ├── README.md                             # Índice maestro y diagrama ER
│   ├── 01_datos_crudos.md                    # Fuentes primarias en data/raw/
│   ├── 02_tablas_procesadas.md               # Paneles Parquet y microdatos depurados
│   ├── 03_artefactos_sentometrics_shiny.md   # Artefactos .rds consolidados y bundle Shiny
│   └── 04_tablas_salida.md                   # Tablas CSV en output/tables/
├── guias/                                    # Convenciones técnicas de programación en R
│   ├── README.md
│   └── estandares_programacion.md
└── sentometrics/                             # Catálogo técnico y documentación oficial del paquete
    ├── README.md
    ├── paper_sentometrics_jss_2021.pdf
    └── manual_referencia_sentometrics_cran.pdf
```

## Secciones

1. [Arquitectura del sistema (`ARCHITECTURE.md`)](ARCHITECTURE.md): visión general del pipeline offline, grafo reactivo de `app/app.R`, sincronización del bundle `.rds` y despliegue continuo en Posit Connect Cloud.
2. [Diseño metodológico (`metodologia.md`)](metodologia.md): motivación económica, alcance urbano (19 localidades, enero de 2022 a septiembre de 2026), depuración de prensa, clustering K-Means y especificación Elastic Net.
3. [Diccionario de datos (`diccionario_datos/`)](diccionario_datos/README.md): tipos de variables, rangos verificados, nulabilidad, llaves `PK`/`FK` y linaje de las cuatro capas de datos.
4. [Guías de estilo en R (`guias/`)](guias/README.md): convenciones de estructura (`----`), rutas relativas con `{here}`, manejo de conflictos con `{conflicted}`, pipe nativo `|>` y validaciones con `stopifnot()`.
5. [Referencia de `sentometrics` (`sentometrics/`)](sentometrics/README.md): catálogo de funciones usadas en el pipeline, paper JSS de Ardia et al. (2021) y manual oficial de CRAN.

Volver al [README principal](../README.md).
