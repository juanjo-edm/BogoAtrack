# Informe técnico (`reports/`)

Esta carpeta contiene el informe técnico de síntesis del proyecto Bogo-Atrack en formato Quarto (`.qmd`) y su versión compilada en PDF.

```text
reports/
├── README.md
├── informe_tecnico.qmd      # Fuente reproducible en Quarto (6 páginas)
└── informe_tecnico.pdf      # Documento PDF compilado
```

## Contenido del informe

1. Pregunta de investigación y motivación económica.
2. Fuentes de datos, curaduría de Google News RSS y análisis exploratorio por localidad y modalidad.
3. Metodología: clustering K-Means validado por siluetas, pipeline `sentometrics` (36 series) y modelo Elastic Net con validación fuera de muestra frente a `AR(1)`.
4. Resultados empíricos: divergencia entre tasas per cápita y conteos brutos, brecha en hurto de motocicletas e independencia entre clústeres de sentimiento puro y hurtos.
5. Arquitectura reproducible, tablero Shiny y controles de robustez.

## Compilación

Desde la raíz del repositorio (con los datos procesados generados por `scripts/master.R`):

```bash
quarto render reports/informe_tecnico.qmd --to pdf
```

Volver al [README principal](../README.md).
