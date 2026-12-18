# Guías técnicas y estándares de programación

Esta carpeta recoge las normas de desarrollo, estilo y reproducibilidad seguidas en los scripts de R del proyecto.

## Documentos disponibles

- [`estandares_programacion.md`](estandares_programacion.md): organización con índice interactivo en RStudio (`----`), rutas relativas con `{here}`, resolución explícita de conflictos con `{conflicted}`, pipe nativo `|>`, estilo Tidyverse y validaciones con `stopifnot()`.

## Principios básicos

1. Reproducibilidad limpia: ningún script usa `setwd()` ni rutas absolutas locales.
2. Navegabilidad: cada sección usa cabeceras `# N. ----` visibles en el Document Outline de RStudio (`Cmd + Shift + O` / `Ctrl + Shift + O`).
3. Control de dependencias: todas las librerías y prioridades de `{conflicted}` se declaran al inicio del archivo.
4. Validación defensiva: comprobaciones con `stopifnot()` para detectar dimensiones inesperadas, nulos o columnas faltantes.

Volver al [índice de documentación](../README.md) o al [README principal](../../README.md).
