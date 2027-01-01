<p><img src="../../website/assets/web-icon.webp" width="72" height="72" alt="ClipArray" /></p>

# ClipArray

> ClipArray antes se llamaba ShotMap. Los instaladores y las capturas anteriores aún pueden mostrar el nombre original.

[![Última versión](https://img.shields.io/github/v/release/ixiehao/ClipArray?display_name=tag&label=release&color=2563eb)](https://github.com/ixiehao/ClipArray/releases/latest)
[![Verificación](https://img.shields.io/github/actions/workflow/status/ixiehao/ClipArray/ci.yml?branch=main&label=verify)](https://github.com/ixiehao/ClipArray/actions/workflows/ci.yml)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111827?logo=apple)](https://github.com/ixiehao/ClipArray/releases/latest)
[![Licencia MIT](https://img.shields.io/badge/license-MIT-059669)](../../LICENSE)

[English](../../README.md) · [简体中文](README.zh-CN.md) · [Français](README.fr.md) · [Русский](README.ru.md) · [Español](README.es.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

<img src="../../website/assets/share-highlights-es.png" width="820" alt="ClipArray (antes ShotMap) — Encuentra vídeos por sus mejores tomas y reúne nueve fotogramas con códigos de tiempo." />

**La app para macOS está disponible en 7 idiomas:** English · 简体中文 · Français · Русский · Español · 日本語 · 한국어. Todos incluidos en una sola descarga.

**¿Qué archivo abrir cuando tienes tantos vídeos?** ClipArray es una herramienta gratuita y de código abierto para Mac que crea mosaicos de fotogramas. Empieza con las sugerencias automáticas y elige en la línea de tiempo los momentos destacados que quieres conservar.

Guarda un mosaico por vídeo. Activa los nombres de archivo y los códigos de tiempo para localizar el original y su posición exacta. Exporta en PNG, JPG o WebP, de uno en uno o por lotes. Todo se procesa en tu Mac.

Si quieres etiquetar momentos en los vídeos originales y buscar por etiqueta o escena en tu videoteca, prueba [ClipLocate](https://ixiehao.github.io/ClipLocate/).

> **Empieza aquí:** [Descargar para macOS](https://github.com/ixiehao/ClipArray/releases/latest) · DMG para Apple Silicon / Intel · macOS 13 o posterior · Apple Silicon e Intel

> **[Versión preliminar 2 para Windows](https://github.com/ixiehao/ClipArray/releases/tag/windows-v0.1.0-preview.2)** · Para Windows 11 x64. Extrae por completo el ZIP y abre `ShotMap.exe`. .NET 10 Desktop Runtime, FFmpeg y ffprobe vienen incluidos. No hace falta instalarlos por separado. Esta versión está sin firmar.

<a href="../../website/assets/tears-of-steel-storyboard.webp"><img src="../../website/assets/contact-sheet-1280.webp" width="820" alt="Nueve fotogramas de Tears of Steel con códigos de tiempo, exportados con ClipArray" /></a>

> **Vídeo de demostración:** *Tears of Steel* (2012) © Blender Foundation / Blender Institute, con licencia [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Las capturas y la animación usan este vídeo.

## ¿Mucho material de edición? Mira los mosaicos antes de abrir un clip.

Compara los mosaicos de tus clips para decidir qué archivos abrir. Muestra los códigos de tiempo para localizar el momento en el vídeo original.

- **Recuerdos personales y familiares:** localiza un cumpleaños, un viaje, una puesta de sol o los primeros pasos de un niño sin abrir cada archivo.
- **Organización de carpetas:** guarda un mosaico junto a cada vídeo original y añade marcas de tiempo y nombres de archivo si los necesitas.

## Del vídeo al mosaico en tres pasos

| 1. Añade vídeos | 2. Elige los momentos | 3. Guarda el mosaico |
| --- | --- | --- |
| Arrastra un vídeo o añade varios a la cola. | Usa Selección auto y ajusta los fotogramas a mano. | Exporta un PNG, JPG o WebP junto al vídeo original. |

<a href="../../website/assets/workspace-es.webp"><img src="../../website/assets/workspace-es-1280.webp" width="900" alt="ClipArray en español creando un mosaico de Tears of Steel" /></a>

## Elige las imágenes y su presentación

- **Una primera selección automática:** da prioridad a imágenes nítidas y variadas, intentando reducir los fotogramas negros, borrosos o casi repetidos.
- **Tú decides qué conservar:** usa la rueda del ratón o el trackpad sobre la vista previa o la tira de miniaturas. Mantén pulsada Opción para ajustar con más precisión. La selección automática conserva tus elecciones y completa los espacios restantes.
- **Varios vídeos de una vez:** procesa un lote, ve cómo se completa la vista previa y pausa al terminar el vídeo actual.
- **Imágenes fáciles de ver y compartir:** exporta PNG, JPG o WebP, con nombres de archivo y códigos de tiempo opcionales para volver al vídeo original.
- **Un diseño a tu medida:** elige cuadrículas de 3 × 3 a 8 × 8, proporciones, anchura de imagen y color de fondo.
- **Hecho para Mac:** una app nativa con siete idiomas y apariencia clara, oscura o del sistema.

Compatible con MP4, MOV, MPEG y otros formatos de vídeo admitidos por macOS.

### Mira cómo funciona

Esta demostración muestra el paso de un mosaico terminado a la selección manual. Puedes localizar un momento en la línea de tiempo, elegir otra imagen en la galería y guardar el resultado.

<a href="../../website/assets/manual-es.webp"><img src="../../website/assets/manual-es-1280.webp" width="900" alt="Selección manual en ClipArray, con línea de tiempo y fotogramas candidatos" /></a>

[Ver la demostración animada](../assets/video-to-storyboard-demo.gif)

## Descargar e instalar

Abre la [última versión](https://github.com/ixiehao/ClipArray/releases/latest) y elige **Apple Silicon** para un Mac con chip de Apple (como la serie M) o **Intel** para un Mac Intel. Abre el `.dmg` y arrastra **ClipArray.app** (o **ShotMap.app** en versiones anteriores) a **Aplicaciones**. Ambos instaladores incluyen los siete idiomas.

La página de la versión incluye una suma de comprobación SHA-256 para verificar la descarga. ClipArray aún no está notarizado por Apple. Si macOS pide confirmar el desarrollador, haz clic con la tecla Control pulsada en la app dentro de Aplicaciones, elige **Abrir** y vuelve a confirmar con **Abrir**. No necesitas reducir la seguridad del sistema.

### Elegir el idioma

Usa el menú de idiomas de la barra de menús de macOS para cambiar al instante, sin reiniciar ni vaciar la cola. Al abrirse por primera vez, ClipArray usa el idioma del sistema si está disponible; en caso contrario, usa inglés. Después recuerda tu elección.

## Tus vídeos se quedan en tu Mac

ClipArray no requiere cuenta, no hace seguimiento ni sube vídeos a la nube. Tampoco incluye Electron, FFmpeg ni un entorno de ejecución de Python. La comprobación opcional de actualizaciones solo consulta información pública de las versiones de GitHub; nunca envía vídeos ni datos de uso.

## Ayuda, comentarios y comunidad

- **¿Es tu primera vez con ClipArray?** Visita la [web oficial](https://ixiehao.github.io/ClipArray/es/) para ver una presentación breve y capturas reales.
- **¿Necesitas ayuda, has encontrado un fallo o tienes una idea?** Consulta [Soporte](../SUPPORT.md) y usa un [formulario de incidencias](https://github.com/ixiehao/ClipArray/issues/new/choose) para errores reproducibles y propuestas concretas.
- **¿Quieres preguntar o compartir tu experiencia?** Participa en [GitHub Discussions](https://github.com/ixiehao/ClipArray/discussions).
- **¿Quieres colaborar?** Lee [CONTRIBUTING.md](../CONTRIBUTING.md). Comunica los problemas de seguridad mediante el [canal privado](https://github.com/ixiehao/ClipArray/security/advisories/new).
- **Información del proyecto:** [CHANGELOG.md](../CHANGELOG.md) · [PRIVACY.md](../PRIVACY.md) · [Desarrollador: ixiehao](https://github.com/ixiehao)

## Derechos y licencias

- El código Swift, la documentación y el icono de la aplicación son creaciones originales del proyecto, publicadas bajo la [licencia MIT](../../LICENSE).
- La app usa libwebp para codificar WebP y no incluye SDK de análisis ni recursos de MoviePrint. Consulta las licencias de terceros en [NOTICE.md](../NOTICE.md).
- Los SVG de [Tabler Icons Outline](https://github.com/tabler/tabler-icons) se usan sin modificar bajo la [licencia MIT](../../ThirdPartyLicenses/TablerIcons-MIT.txt). La fuente Noto Sans CJK incluida usa la [SIL Open Font License 1.1](../../ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt). Consulta [NOTICE.md](../NOTICE.md).
- El vídeo de demostración es *Tears of Steel* (2012) © Blender Foundation / Blender Institute, con licencia [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).
- Procesa solo vídeos que te pertenezcan o que tengas autorización para analizar. Crear un mosaico no concede derechos para publicar ni redistribuir el vídeo original.

## Documentación de desarrollo

[Índice](../README.md) · [Desarrollo y validación](../DEVELOPMENT.md) · [Mantenimiento de la web](../WEBSITE.md).

El código de la web oficial está en `website/`; `docs/` contiene la documentación de mantenimiento.
