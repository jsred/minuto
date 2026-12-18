<p align="right"><a href="README.md">English</a> · <strong>Español</strong></p>

<p align="center"><img src="Assets/Minuto.png" width="88" height="88" alt="Minuto"></p>
<h1 align="center">Minuto</h1>
<p align="center">Mirá cuánto falta para tu próxima reunión y entrá a la llamada desde la barra de menús de tu Mac.</p>
<p align="center">
  <a href="https://github.com/jsred/minuto/releases/latest"><strong>Descargar para macOS</strong></a>
  · Apple Silicon · macOS 14 o posterior · <a href="LICENSE">MIT</a>
</p>

<p align="center">
  <img src="Assets/Agenda.svg" width="720" alt="Agenda de ejemplo. Faltan ocho minutos para la revisión de diseño. El menú permite entrar a Google Meet, copiar el enlace o ver el día en Google Calendar.">
</p>

Pasá el cursor sobre el calendario para ver el título de la reunión. Hacé clic para consultar la agenda de siete días. Una hora antes de la reunión empieza la cuenta regresiva.

Minuto lee los calendarios sincronizados con macOS, así que podés cerrar Calendario de Apple y Notion Calendar.

Minuto usa el idioma de macOS. Para cambiarlo, abrí **Idioma** (o **Language**) y elegí **Español** o **English**. Para volver a la configuración de macOS, elegí **Usar idioma del sistema**.

## Primeros pasos

1. **Sincronizá tu calendario.** Si te faltan eventos de Google en Calendario de Apple, abrí **Ajustes del Sistema → Cuentas de internet**, agregá o elegí tu cuenta de Google y activá **Calendarios**.
2. **Instalá Minuto.** Descargá el ZIP que termina en `-arm64.zip` desde la [última versión](https://github.com/jsred/minuto/releases/latest). Descomprimilo, mové **Minuto.app** a **Aplicaciones** y abrilo.
3. **Permití el acceso completo a Calendarios** cuando macOS lo pida. Minuto necesita ese permiso para leer los eventos. Nunca los crea, modifica ni elimina.
4. **Elegí tus calendarios.** Hacé clic en el ícono de la barra de menús y abrí **Calendarios**. Podés combinar calendarios de Google, iCloud y otras cuentas de tu Mac.

> [!NOTE]
> Minuto tiene una firma ad hoc y todavía no está notarizado por Apple. Si macOS lo bloquea, consultá la [guía de Apple para abrir apps descargadas](https://support.apple.com/es-lamr/102445) antes de decidir si querés abrirlo.

## Entrar a una reunión

Elegí **Entrar a Google Meet** en la parte superior del menú. El nombre cambia según el servicio. Minuto reconoce enlaces de **Google Meet, Zoom, Microsoft Teams, Webex, Whereby y Jitsi**.

**¿Llegás tarde?** A los cinco minutos, la próxima reunión pasa a tener prioridad. Buscá la que sigue en curso en **Hoy** y abrí su submenú para entrar o elegir **Copiar enlace**.

**¿Qué aparece primero?** Las reuniones con invitados o enlace de llamada tienen prioridad sobre los demás eventos con horario. Los eventos de todo el día solo aparecen en la agenda. Minuto omite los eventos cancelados, rechazados o terminados.

## Atajos del menú

| Acción | Opción del menú |
| --- | --- |
| Abrir una fecha en el navegador | **Ver día en Google Calendar** en el submenú de un evento. Se abre con la cuenta de Google predeterminada del navegador. |
| Volver a la selección automática | **Calendarios → Restablecer selección automática** |
| Volver a leer los eventos de la Mac | **Actualizar** o presioná <kbd>⌘</kbd> <kbd>R</kbd> con el menú abierto |
| Iniciar Minuto junto con la Mac | **Abrir al iniciar sesión** |
| Comprobar si hay una versión nueva de Minuto | **Buscar actualizaciones…** |

## Si algo falla

**Aparece un `!` junto al calendario.** Abrí **Ajustes del Sistema → Privacidad y seguridad → Calendarios** y dale **acceso completo** a Minuto.

**Falta una reunión.** Si la ves en Calendario de Apple, marcá su calendario en **Calendarios** y elegí **Actualizar**. Si tampoco aparece ahí, revisá **Calendarios → Cuentas de internet…**. Minuto no puede leer eventos guardados únicamente en bases de datos de Notion.

**Falta el botón para entrar.** Minuto busca un enlace HTTPS compatible en la URL, la ubicación, las notas y el título del evento. Si el enlace no se sincronizó, elegí **Ver día en Google Calendar** y abrí la invitación original.

## Privacidad y actualizaciones

Minuto lee los eventos en tu Mac mediante EventKit. Guarda el idioma elegido, la selección de calendarios y los recuentos totales en las preferencias locales. Los títulos, enlaces de llamadas y credenciales de Google quedan fuera de esas preferencias.

Minuto consulta GitHub solo cuando le pedís que busque una versión nueva. [Sparkle](https://sparkle-project.org/) verifica las firmas del catálogo de actualizaciones y del archivo descargado antes de instalarlo.

## Compilación y pruebas

[![Pruebas en macOS](https://github.com/jsred/minuto/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/jsred/minuto/actions/workflows/ci.yml)

Minuto usa Swift, AppKit y EventKit. Instalá las herramientas de línea de comandos de Xcode y ejecutá estos comandos desde la raíz del repositorio.

```sh
./build.sh
./test.sh
```

La compilación verifica la descarga de una versión fija de Sparkle y genera `build/Minuto.app`. Las pruebas usan eventos simulados, preferencias aisladas y un portapapeles temporal. Podés ejecutarlas sin cuenta de Google ni permisos de Calendarios.

[GitHub Actions](https://github.com/jsred/minuto/actions/workflows/ci.yml) ejecuta ambos comandos en cada push y pull request. Las pruebas exigen un 100 % de cobertura de líneas, funciones y regiones en los archivos Swift de la app. Abrí `build/coverage/html/index.html` o descargá el informe **coverage** desde GitHub Actions.

Para generar un ZIP local, ejecutá `./release.sh prepare`. Publicar una versión firmada requiere la clave de firma del responsable del proyecto en el Llavero.

## Licencia

[MIT](LICENSE) © Julian Suarez
