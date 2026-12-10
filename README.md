# ATR — Audio Transcription Recorder

App de barra de menú para macOS que detecta llamadas (Zoom, Teams, Slack,
FaceTime, Google Meet en el navegador), pregunta si quieres grabarlas, y
genera una transcripción en texto plano 100% local (sin enviar nada a
internet) usando [whisper.cpp](https://github.com/ggml-org/whisper.cpp).

## Cómo funciona

1. Vive en la barra de menú (ícono de micrófono), sin ventana ni ícono en el Dock.
2. Detecta cuando abres/activas Zoom, Teams, Slack o FaceTime, o cuando tienes
   una pestaña de `meet.google.com` activa en Chrome o Safari.
3. Te muestra un popup: "¿Grabar esta llamada?".
4. Si aceptas, graba tu micrófono y (si está habilitado) el audio del sistema
   (la voz de la otra persona) con ScreenCaptureKit.
5. Al terminar la llamada (o al pulsar "Detener y transcribir" en el menú),
   mezcla ambas pistas, las pasa por Whisper localmente, y guarda un `.txt`
   en la carpeta que configures (`YYYY-MM-DD_HH-mm_NombreApp.txt`).

Todo el procesamiento (grabación, mezcla, transcripción) ocurre en tu Mac.
Nada se sube a internet.

## Requisitos

- macOS 13 o superior.
- [Homebrew](https://brew.sh) con `whisper-cpp` instalado:
  ```bash
  brew install whisper-cpp
  ```
- Un modelo de Whisper descargado:
  ```bash
  mkdir -p ~/Library/Application\ Support/ATR/models
  curl -L -o ~/Library/Application\ Support/ATR/models/ggml-base.bin \
    https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin
  ```
  Modelos más grandes (`ggml-small.bin`, `ggml-medium.bin`) son más precisos
  pero más lentos; cambia la ruta en Ajustes si usas otro.

## Compilar y ejecutar

```bash
./build_app.sh   # compila y empaqueta ATR.app
open ATR.app
```

## Permisos de macOS (se piden la primera vez)

- **Micrófono**: para grabar tu voz.
- **Grabación de pantalla y audio del sistema** (Ajustes del Sistema →
  Privacidad y Seguridad → Grabación de pantalla): para capturar el audio de
  la otra persona en la llamada. Si no lo concedes, la app sigue grabando
  solo tu micrófono.
- **Automatización / Eventos de Apple**: para poder preguntarle a Chrome o
  Safari si tienes una pestaña de Google Meet abierta.
- **Notificaciones**: para avisarte cuando una transcripción está lista.

Si cambias el permiso de Grabación de pantalla y la captura de audio del
sistema deja de funcionar, cierra la app por completo y vuelve a abrirla
(a veces macOS necesita un relanzamiento para aplicar el cambio).

## Abrir al iniciar sesión

Ya añadido como Elemento de Inicio de Sesión. Para gestionarlo manualmente:
Ajustes del Sistema → General → Elementos de Inicio de Sesión → busca `ATR`.

## Ajustes dentro de la app

Desde el menú de la barra de estado → "Ajustes…":
- Carpeta donde se guardan las transcripciones.
- Idioma de transcripción (automático, español, inglés).
- Activar/desactivar captura de audio del sistema.
- Qué apps vigilar para detectar llamadas.

## Limitaciones conocidas

- La detección de Google Meet depende de poder preguntar por AppleScript la
  URL de la pestaña activa en Chrome/Safari; si usas otro navegador no se
  detecta (puedes grabar manualmente con "Grabar ahora" en el menú).
- No hay diarización (no distingue quién dijo qué), solo transcribe el audio
  mezclado.
- whisper-cli corre con el modelo `base`: buen balance precisión/velocidad.
  Para más precisión, descarga `ggml-small.bin` o `ggml-medium.bin` y
  actualiza la ruta en Ajustes.
- Es una app sin firma de Apple Developer (firmada ad-hoc localmente), así
  que solo corre en el Mac donde la compilas; no está pensada para
  distribuirse como binario a otras personas.

## Modos de diagnóstico

```bash
./ATR.app/Contents/MacOS/ATR --test-record   # graba 3s de mic y transcribe
./ATR.app/Contents/MacOS/ATR --test-system    # prueba mic + audio del sistema
```

## Estructura del proyecto

```
Sources/ATR/            # código fuente Swift
Package.swift           # definición del paquete Swift
build_app.sh            # compila y empaqueta ATR.app
```
