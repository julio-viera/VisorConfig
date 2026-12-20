# Visor Config

[English](README.md) · [Français](README.fr.md) · [Português](README.pt.md) · [Deutsch](README.de.md) · [Italiano](README.it.md)

[Versiones y descargas](RELEASES.md)

<img src="docs/images/visor-config.svg" width="300" alt="Visor Config">

Visor Config es una aplicación multiplataforma para ver, editar, validar y comparar archivos de configuración. Permite resaltar la sintaxis y exportar los datos a varios formatos.

## Archivos y pestañas

- **Formatos** — JSON, JSONC, YAML (`.yaml`, `.yml`), TOML, INI (`.ini`, `.cfg`), dotenv (`.env`, `.env.local`) y Java Properties (`.properties`).
- **Pestañas** — Al abrir un archivo, la pestaña muestra el progreso de la carga. Al volver a ella, recuperas el formato, el esquema, el cursor, la selección y la posición de desplazamiento.
- **Comparación** — Compara dos pestañas lado a lado y navega entre las diferencias resaltadas.

Al cerrar la aplicación, **Descartar** afecta solo al documento indicado. **Descartar todos los cambios** cierra la aplicación sin guardar los cambios pendientes de ninguna pestaña.

## Archivos grandes

Los archivos de hasta 32 MiB se abren completos. Los de mayor tamaño se abren por páginas en modo de solo lectura. La numeración de líneas vuelve a empezar en cada página y la búsqueda de texto recorre todo el archivo. Hasta 256 MiB puedes pulsar **Habilitar edición y vistas** para cargarlo completo.

El editor virtualizado permite editar varias líneas directamente. Si alguna línea supera las 65.536 unidades UTF-16, usa el lápiz para editar por fragmentos.

## Vistas y edición

| Vista | Uso |
| --- | --- |
| Texto | Edita con resaltado de sintaxis y números de línea. Formatea o minifica el documento. |
| Árbol | Despliega secciones, edita valores y copia valores o rutas. |
| Grafo / Radial | Explora la estructura del documento. Despliega ramas, desplázate y ajusta el zoom. |
| Tabla | Consulta y edita filas de una lista de objetos con los mismos campos. |

![Vista de árbol con dos perfiles de ejemplo](docs/images/tree.png)

Pulsa **Ctrl+F** (**⌘F** en macOS) para buscar y **Enter** para avanzar al siguiente resultado. Tras el último, vuelves al primero. Activa **Mostrar minimapa** en la configuración para desplazarte con un clic o arrastrando.

Busca en el documento activo por texto o JSONPath. La barra de estado muestra los errores de sintaxis. Para JSON, usa **Esquema** para validar con un JSON Schema. Para comparar versiones, abre ambos archivos en pestañas separadas y selecciona **Comparar JSON** para ver los cambios resaltados lado a lado.

## Exportación

- Convierte datos a JSON, YAML, TOML, INI, dotenv o Java Properties cuando el formato de destino admite su estructura.
- Exporta datos tabulares a CSV. Por ejemplo, abre una lista de perfiles con los mismos campos, cambia a **Tabla** y elige CSV en **Exportar**.
- Exporta el grafo visible a PNG o SVG. Despliega las ramas que quieras incluir antes de exportar.

![Vista de tabla de los perfiles de ejemplo](docs/images/table.png)

![Vista de grafo de los perfiles de ejemplo](docs/images/graph.png)

## Apariencia

Elige el tema claro u oscuro o sigue el del sistema. También puedes ajustar la paleta de colores, la fuente y su tamaño.

![Editor JSON en modo oscuro con la paleta Amatista](docs/images/editor-json.png)

![Editor YAML en modo claro con la paleta Océano](docs/images/editor-yaml.png)

![Editor dotenv en modo oscuro con la paleta Ámbar](docs/images/editor-env.png)

[Licencia GPL 3](LICENSE)
