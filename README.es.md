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

## Configuración

Abrí **Minuto** desde Finder o Spotlight, o elegí **Configuración…** en la barra de menús. También podés presionar **⌘,** con el menú abierto. Los cambios se guardan al instante. Si cerrás la ventana, Minuto sigue en la barra. Cuando se abre al iniciar sesión, la ventana queda cerrada.

- **General** permite elegir español, inglés o el idioma del sistema, abrir Minuto al iniciar sesión y buscar actualizaciones.
- **Calendarios** muestra los calendarios agrupados por cuenta. Marcá los que querés ver en la agenda.
- **Transcripción** permite elegir el idioma predeterminado de las reuniones y si se incluye el audio de la Mac. Podés cambiar ambos antes de cada reunión.
- **Granola** permite administrar la clave personal y elegir si la opción de enviar la transcripción para generar el resumen aparece marcada.
- **Linear** permite conectar una clave de solo lectura para elegir issues desde Tareas de hoy.

## Primeros pasos

1. **Sincronizá tu calendario.** Si te faltan eventos de Google en Calendario de Apple, abrí **Ajustes del Sistema → Cuentas de internet**, agregá o elegí tu cuenta de Google y activá **Calendarios**.
2. **Instalá Minuto.** Descargá el ZIP que termina en `-arm64.zip` desde la [última versión](https://github.com/jsred/minuto/releases/latest). Descomprimilo, mové **Minuto.app** a **Aplicaciones** y abrilo.
3. **Permití el acceso completo a Calendarios** cuando macOS lo pida. Minuto necesita ese permiso para leer los eventos. Nunca los crea, modifica ni elimina.
4. **Elegí tus calendarios.** Abrí **Configuración… → Calendarios**. Podés combinar calendarios de Google, iCloud y otras cuentas de tu Mac.

> [!NOTE]
> Minuto tiene una firma ad hoc y todavía no está notarizado por Apple. Si macOS lo bloquea, consultá la [guía de Apple para abrir apps descargadas](https://support.apple.com/es-lamr/102445) antes de decidir si querés abrirlo.

## Entrar a una reunión

Elegí **Entrar a Google Meet** en la parte superior del menú. El nombre cambia según el servicio. Minuto reconoce enlaces de **Google Meet, Zoom, Microsoft Teams, Webex, Whereby y Jitsi**.

**¿Llegás tarde?** A los cinco minutos, la próxima reunión pasa a tener prioridad. Buscá la que sigue en curso en **Hoy** y abrí su submenú para entrar o elegir **Copiar enlace**.

**¿Qué aparece primero?** Las reuniones con invitados o enlace de llamada tienen prioridad sobre los demás eventos con horario. Los eventos de todo el día solo aparecen en la agenda. Minuto omite los eventos cancelados, rechazados o terminados.

## Tareas de hoy

Abrí **Tareas de hoy** en el menú de Minuto o presioná <kbd>⌘</kbd> <kbd>T</kbd> con el menú abierto. Escribí una tarea y presioná <kbd>Enter</kbd> para agregarla. Marcá la casilla cuando la termines. El menú muestra cuántas completaste del total.

Hacé clic en el texto para editarlo o en la papelera para eliminar la tarea. Usá las flechas para revisar días anteriores o planificar los próximos. Cada día tiene su propia lista y los pendientes quedan en su fecha original.

### Agregar issues de Linear

1. En **Configuración… → Linear → API de Linear…**, elegí **Crear clave en Linear**. En [Security & Access](https://linear.app/settings/account/security), creá una clave personal con solo el permiso **Read**. Podés limitarla a los equipos que te interesan.
2. Pegá la clave en Minuto y elegí **Guardar**. Queda en el Llavero de la Mac. **Desconectar** quita la clave local y conserva las tareas que ya agregaste. Para revocarla, usá Linear.
3. Abrí **Tareas de hoy → Linear…**. Minuto consulta los issues abiertos que tenés asignados. Buscá por título o identificador, marcá uno o varios y elegí **Agregar**. El destino es el día que estás viendo. Si ya agregaste un issue a ese día, aparece marcado y no se duplica.

Hacé clic en el identificador de una tarea para abrir el issue en Linear. Minuto guarda el título, los identificadores y el enlace de los issues que elegís. Las tareas son copias locales. Editarlas, completarlas o eliminarlas no cambia nada en Linear. Los cambios posteriores en Linear tampoco modifican la copia.

## Transcribir y tomar notas

La transcripción requiere macOS 26 o posterior. La agenda y las tareas funcionan desde macOS 14.

1. Elegí **Transcribir evento…** en la agenda o **Nueva transcripción…** para una reunión sin evento. Abrir el enlace de una llamada nunca inicia la captura.
2. Revisá el título y elegí español o inglés para toda la reunión. El primer uso puede descargar un modelo de Apple. Desmarcá **Incluir todo el audio de la Mac** para usar solo el micrófono. Con la opción activada también se escucha cualquier otra app que reproduzca sonido. Silenciá las demás apps y usá auriculares para evitar ecos.
3. Usá **Copiar aviso** para compartir el texto vos mismo. Minuto no envía mensajes ni se suma a la llamada. Avisales a todos y confirmá que aceptaron antes de elegir **Iniciar**. Permití el acceso al micrófono y, si corresponde, al audio del sistema.
4. Esperá a ver **Transcribiendo** y el punto ● en la barra. Escribí tus notas en la ventana. Cerrar la ventana mantiene la captura activa. Volvé a abrirla desde el menú. **Pausar** detiene ambas entradas y **Reanudar** las vuelve a abrir. Los fragmentos aparecen al quedar confirmados, con el tiempo transcurrido y el origen del audio. La etiqueta Mac agrupa a los interlocutores remotos.
5. Elegí **Finalizar** para abrir el resumen. Buscá por título, notas, resumen o transcripción en **Historial de reuniones…**. Elegí una reunión de la lista para leerla o **Eliminar…** para borrarla del historial local.

Si falta la voz de la llamada, revisá **Ajustes del Sistema → Privacidad y seguridad → Grabación de pantalla y audio del sistema** y **Micrófono**. Concedé solo acceso al audio del sistema si aparece esa opción. Si macOS pide reiniciar Minuto, finalizá primero. Si falla el reconocimiento, podés seguir tomando notas y reintentar con **Reanudar**.

Minuto usa SpeechAnalyzer en la Mac y libera las entradas al pausar o finalizar. Revisá los nombres, las cifras y los compromisos contra la transcripción. Un resumen automático puede omitir o interpretar mal un dato.

### Resúmenes con Granola

Al finalizar, Minuto guarda extractos locales y destaca posibles decisiones, tareas y responsables. Esto funciona sin conexión y sin cargar un modelo de lenguaje. Para obtener un resumen de Granola, podés conectar una cuenta Business o Enterprise con acceso a la [API de Granola](https://docs.granola.ai/introduction).

1. En Minuto, abrí **Configuración… → Granola → API de Granola… → Crear clave en Granola**. Se abre **Connect → Personal API keys** en Granola. Elegí **Create new key**, marcá solo **Personal notes** y generá la clave.
2. Volvé al cuadro que quedó abierto en Minuto, pegá la clave y elegí **Guardar**. Queda en el Llavero de la Mac. Después podés cambiarla o elegir **Desconectar**. Para revocarla, usá Granola.
3. Con una clave configurada, **Enviar a Granola al finalizar** respeta tu preferencia de **Configuración… → Granola**. Al principio aparece marcado. Desmarcalo para mantener esa reunión en la Mac. Elegí las opciones antes de usar **Copiar aviso** y pedí el consentimiento de todos. Podés cerrar la app de Granola durante la reunión.
4. Si elegiste enviar, al finalizar Minuto manda el título, la hora de inicio, un identificador de Minuto y la transcripción con tiempos y origen del audio. Granola crea una nota privada en tu cuenta. Cuando llega el resumen, reemplaza los extractos en el historial. Eliminar la reunión en Minuto conserva la copia en Granola.

Si falla la conexión o cerrás Minuto mientras esperás, los extractos siguen disponibles. Desde el historial podés confirmar **Enviar a Granola** para reintentar con el mismo identificador. Si Granola detecta otra reunión similar, Minuto conserva el resumen local. Las transcripciones de más de 200.000 caracteres con etiquetas y tiempos quedan en la Mac.

## Atajos del menú

| Acción | Opción del menú |
| --- | --- |
| Abrir una fecha en el navegador | **Ver día en Google Calendar** en el submenú de un evento. Se abre con la cuenta de Google predeterminada del navegador. |
| Volver a la selección automática | **Configuración… → Calendarios → Restablecer selección automática** |
| Volver a leer los eventos de la Mac | **Actualizar** o presioná <kbd>⌘</kbd> <kbd>R</kbd> con el menú abierto |
| Iniciar Minuto junto con la Mac | **Configuración… → General → Abrir al iniciar sesión** |
| Comprobar si hay una versión nueva de Minuto | **Configuración… → General → Buscar actualizaciones…** |

## Si algo falla

**Aparece un `!` junto al calendario.** En **Configuración… → Calendarios**, abrí los permisos de macOS y dale **acceso completo** a Minuto. Una compilación local nueva puede volver a pedir este permiso.

**Falta una reunión.** Si la ves en Calendario de Apple, marcá su calendario en **Configuración… → Calendarios** y elegí **Actualizar**. Si tampoco aparece ahí, revisá **Configuración… → Calendarios → Cuentas de internet…**. Minuto no puede leer eventos guardados únicamente en bases de datos de Notion.

**Falta el botón para entrar.** Minuto busca un enlace HTTPS compatible en la URL, la ubicación, las notas y el título del evento. Si el enlace no se sincronizó, elegí **Ver día en Google Calendar** y abrí la invitación original.

## Privacidad y actualizaciones

Minuto lee los eventos en tu Mac mediante EventKit. Guarda las tareas y su estado, el idioma elegido, la selección de calendarios, los ajustes de las reuniones y los recuentos totales en las preferencias locales. Las tareas funcionan sin permiso de Calendarios y quedan en tu Mac. Minuto no guarda los títulos de los eventos, los enlaces de llamadas ni las credenciales de Google en esas preferencias.

Al iniciar una transcripción, Minuto guarda el título, la fecha, las notas, los fragmentos confirmados y el resumen en `~/Library/Application Support/Minuto/meetings.sqlite`. La base queda en tu cuenta, sin cifrado adicional de la app. Permanece hasta que borres las reuniones y puede incluirse en las copias de seguridad de la Mac. Minuto procesa el audio en memoria. No guarda archivos de audio. Solo comparte el texto de la transcripción y los datos de la reunión con Granola si elegís enviarlos. El audio y las notas manuales quedan en la Mac.

Minuto consulta GitHub solo cuando le pedís que busque una versión nueva. [Sparkle](https://sparkle-project.org/) verifica las firmas del catálogo de actualizaciones y del archivo descargado antes de instalarlo.

## Compilación y pruebas

[![Pruebas en macOS](https://github.com/jsred/minuto/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/jsred/minuto/actions/workflows/ci.yml)

Minuto usa Swift, AppKit y EventKit. Instalá las herramientas de línea de comandos de Xcode y ejecutá estos comandos desde la raíz del repositorio.

```sh
./build.sh
./test.sh
```

La compilación verifica la descarga de una versión fija de Sparkle y genera `build/Minuto.app`. Las pruebas usan eventos simulados, preferencias aisladas y un portapapeles temporal. Podés ejecutarlas sin cuenta de Google ni permisos de Calendarios.

Para compilar necesitás el SDK de macOS 26 o posterior. Las pruebas simulan los dispositivos, los permisos, los modelos, el Llavero y las API de Granola y Linear. No requieren claves ni envían reuniones. Como verificación adicional en macOS 26 o posterior, `./Tests/speech.sh` usa las voces Paulina y Samantha de macOS para probar ambos canales con SpeechAnalyzer real. Puede descargar idiomas de Apple. No abre el micrófono ni escucha otras apps. Elimina el audio sintético temporal al terminar.

[GitHub Actions](https://github.com/jsred/minuto/actions/workflows/ci.yml) ejecuta ambos comandos en cada push y pull request. Las pruebas exigen un 100 % de cobertura de líneas, funciones y regiones en los archivos Swift de la app. Abrí `build/coverage/html/index.html` o descargá el informe **coverage** desde GitHub Actions.

Para generar un ZIP local, ejecutá `./release.sh prepare`. Publicar una versión firmada requiere la clave de firma del responsable del proyecto en el Llavero.

## Licencia

[MIT](LICENSE) © Julian Suarez
