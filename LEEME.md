# Orbe de Dalaran

La IA de Azeroth para WoW Forever. Pregúntale al orbe por misiones, PNJ y objetos:
responde con datos reales del juego y te lleva con la flecha de Polestar.

## Cómo se usa

- **Abrir:** el orbe del minimapa, `/orbe`, o una tecla en Opciones > Teclado > AddOns.
- **Preguntar:** escribe y pulsa Enter o **Preguntar**. Pega ítems y misiones con Shift+clic.
- **Mi misión:** qué te falta en la misión seleccionada del registro.
- **Llévame:** abre la ruta en Polestar, con su flecha y su GPS.
- **Comandos:** `/orbe ruta` (tus misiones de esta zona como ruta), `/orbe objetivo`,
  `/orbe cursor`, `/orbe mision`, `/orbe estado`, `/orbe limpiar`, `/orbe ayuda`.

Las preguntas con un nombre concreto ("¿dónde está Senani?", "¿qué suelta Sangre de
león de montaña?") las responde el addon al instante, sin programa ni internet.

## Instalar

1. **Bájalo:** en la [última release](https://github.com/Jaukedev/orbe-de-dalaran/releases/latest), en Assets,
   baja `OrbeDeDalaran-<versión>.zip` (trae el addon y el programa juntos).
2. **Descomprímelo** dentro de `World of Warcraft\_forever_\Interface\AddOns\`. Tiene que quedar
   `AddOns\OrbeDeDalaran\OrbeDeDalaran.toc` y `AddOns\OrbeDeDalaran\Programa\orbe.exe`.
   Con [Polestar](https://github.com/fitzforge/polestar) instalado tienes rutas, la flecha y los datos de
   misiones. Sin Polestar el Orbe funciona igual: responde con la IA y marca los lugares en el mapa del
   juego, pero sin rutas ni búsqueda de misiones.
3. **Abre el programa** una vez: `AddOns\OrbeDeDalaran\Programa\orbe.exe`. No muestra ventana, aparece
   como un orbe en la bandeja, junto al reloj. Windows puede avisar que es de un editor desconocido:
   "Más información" > "Ejecutar de todas formas".
   - Si tu juego no está en `C:\Program Files (x86)\World of Warcraft\_forever_`, ciérralo
     (clic derecho en el ícono > Cerrar el orbe), abre `Programa\orbe.json` y cambia `"wowDir"`.
4. **Que arranque con Windows:** pulsa `Win+R`, escribe `shell:startup` y Enter. En esa carpeta,
   clic derecho > Nuevo > Acceso directo > elige `orbe.exe` > nómbralo "Orbe de Dalaran".

Sin el programa el addon igual funciona: responde al instante lo que tiene un nombre concreto
(PNJ, misiones, objetos). El programa agrega las preguntas en lenguaje natural.

## Primeros pasos

La primera vez, el orbe abre en **Ajustes**. Abajo, «Primeros pasos» muestra lo que falta:

1. **Agente**: elige quién responde y pulsa Activar (ver abajo).
2. **Polestar**: si no está, instálalo desde CurseForge (trae las rutas y el árbol de talentos).
3. **Juegos para los vuelos**: un botón por juego (Asedio Arcano, Criptas de Karazhan). El
   programa baja la última versión publicada en GitHub y la deja en `Interface\AddOns`; luego `/reload`.

El addon está en inglés, español y portugués (según el idioma del juego), y el agente responde
en ese mismo idioma.

## Configurar el agente (quién responde)

En el juego: **`/orbe ajustes`** (o la pestaña **Ajustes** del orbe) > **Quién te responde** >
elige uno > **Guardar y probar**. Debajo te dice "Listo: ahora te responde …" o qué falta.
Se puede cambiar cuando quieras; queda guardado en `Programa\orbe.json`.

### Local (gratis, sin internet ni cuenta)

Entiende poco, pero sirve para preguntas simples sobre PNJ, misiones y objetos.

1. Instala [Ollama](https://ollama.com/download).
2. En PowerShell: `ollama pull qwen2.5:3b` (unos 2 GB, una sola vez).
3. En Ajustes elige **Local** > Guardar y probar.

No hace falta dejar Ollama abierto: el orbe lo prende al llegar una pregunta y lo apaga
tras 10 minutos sin uso. Va por CPU para no quitarle memoria de video al juego
(`"gpuLayers"` en `orbe.json` si quieres usar la GPU). Otro modelo: `"model"` en `orbe.json`.

### Claude (tu suscripción de Claude)

El que mejor entiende: recuerda la conversación, busca en la web y arma builds de talentos.

1. Instala Claude Code: en PowerShell, `npm install -g @anthropic-ai/claude-code`
   (o el instalador de [claude.com/claude-code](https://claude.com/claude-code)).
2. Ejecuta `claude` una vez e inicia sesión con tu cuenta. Ciérralo.
3. En Ajustes elige **Claude**, el modelo (Haiku rápido, Sonnet equilibrado, Opus el más
   capaz) > Guardar y probar.

Corre encerrado: sin herramientas que toquen tu PC (solo búsqueda web), sin tus ajustes ni
proyectos, en una carpeta vacía (`Programa\agente`). Si `claude` está en otro lugar, pon su
ruta en `orbe.json`, en `"claude": {"exe": "..."}`.

### En el juego: ver si está activo y activarlo

En **Ajustes**, al elegir un agente se ve al momento si está **Activo** o qué le falta. El
botón **Activar** abre justo lo que falta: el instalador de Claude Code y su inicio de sesión,
la página para crear la clave y el Bloc de notas donde pegarla, o la descarga de Ollama y su
modelo. Al terminar, pulsa **Revisar** o **Guardar y probar**.

### ChatGPT (API de OpenAI, de pago por uso)

Se paga aparte de la suscripción de ChatGPT (centavos por pregunta). Busca en la web.

1. En Ajustes elige **ChatGPT** y el modelo (Rápido, Equilibrado o Máximo).
2. **Activar**: se abre [platform.openai.com/api-keys](https://platform.openai.com/api-keys) y el
   Bloc de notas. Crea una clave (empieza con `sk-`), pégala, guarda y cierra.
3. **Guardar y probar**.

### Muse Spark (API de Meta, de pago)

1. Crea una clave en [dev.meta.ai](https://dev.meta.ai) > API keys > Create API key.
2. En Ajustes elige **Muse Spark** y el modelo (Económico es más barato, pero Meta entrena
   con lo que mandas).
3. Pulsa **Poner clave**: se abre el Bloc de notas (puede quedar detrás del juego: Alt+Tab).
   Pega la clave en la línea vacía, guarda (Ctrl+S) y cierra.
4. **Guardar y probar**.

### Otra API compatible con OpenAI (OpenRouter, DeepSeek, Groq…)

1. Cierra el orbe desde la bandeja y edita `Programa\orbe.json`:
   ```json
   "api": { "url": "https://openrouter.ai/api/v1", "model": "nombre-del-modelo", "search": false }
   ```
   `"search": true` usa la Responses API con búsqueda web (solo si tu proveedor la tiene).
2. Vuelve a abrir `orbe.exe`. En Ajustes elige **Otra API** > **Poner clave** > pega la
   clave en el Bloc de notas, guarda y cierra > **Guardar y probar**.

### Otra herramienta de línea de comandos

En `orbe.json`: `"agent": "custom"` y `"custom": {"command": ["mi-cli", "--opcion"]}`. La
pregunta entra por la entrada estándar y la respuesta se lee de la salida.

### Las claves

Se guardan solo en tu PC, en `Programa\clave-muse.txt` o `Programa\clave-api.txt`, y solo se
usan para hablar con esa API. Nunca pasan por el juego ni por el chat. No las subas a
ningún lado.

### Si no responde

- Pasa el mouse por el ícono de la bandeja: dice si está escuchando o pensando.
- Clic derecho en el ícono > **Ver qué hizo (registro)** abre `Programa\orbe.log` con el error.
- Prueba sin el juego: en PowerShell, dentro de `Programa`, `.\orbe.exe preguntar "¿dónde está Senani?"`.

## El programa Orbe (preguntas en lenguaje natural)

`Interface\AddOns\OrbeDeDalaran\Programa\orbe.exe`. **Arranca solo con Windows y corre
invisible** (acceso directo en la carpeta Inicio), como parte del addon: no tienes que
abrirlo. Responde lo que el addon no sabe ("arma una ruta con mis misiones", "¿qué
misión hago primero?") con el modelo local Qwen2.5 3B de Ollama, por CPU para no
quitarle VRAM al juego.

- **En reposo** usa unos 33 MB de RAM y Ollama está apagado. Lo prende al llegar una
  pregunta (la primera tarda unos segundos más) y lo apaga tras 10 minutos sin uso.
- **Ícono en la bandeja** (junto al reloj): clic derecho para ver el registro, abrir la carpeta o cerrar el orbe; doble clic abre el registro.
- **Una sola copia:** si lo abres otra vez desde el escritorio, la nueva se cierra sola.
- **Qué hizo:** `Programa\orbe.log`. **Historial:** `Programa\historial.log`.
- **Configuración:** `Programa\orbe.json` (carpeta del juego, modelo, voz).
- **Quitarlo del inicio:** borra "Orbe de Dalaran" de `shell:startup`.
- **Probar sin el juego:** `orbe.exe preguntar "¿dónde está Senani?"`.
- **Polestar se actualizó:** `orbe.exe index` rehace el índice de nombres.

Nada sale a internet ni pasa por los servidores de Blizzard: la pregunta va por el
registro de chat local (`SendSystemMessage`) y la respuesta vuelve por las ranuras
`OrbeInbox01..60`. El addon solo lee el juego: no automatiza nada.

## Voz (opcional)

Instala Piper con una voz en español y pon en `orbe.json`:
`"voice": {"enabled": true, "piperExe": "C:\\...\\piper.exe", "piperModel": "C:\\...\\es_MX-....onnx"}`.

## Créditos

- Datos: Polestar_QuestDB y Polestar_esMX ([Polestar](https://github.com/fitzforge/polestar)),
  que a su vez vienen de pfQuest y de las tablas del cliente.
- La técnica del puente (registro de chat, ranuras y señales `.wav`) la midieron en
  Forever [wow-ai](https://github.com/chelinho139/wow-ai) y
  [claude-chat](https://github.com/chriswa/wow-addon-claude-chat).

## Para desarrollar

- `companion/`: el programa en Go (sin dependencias). `go test .` y `go build -ldflags "-H=windowsgui" -o orbe.exe .` (sin ventana de consola)
- `companion/cmd/texgen`: dibuja las texturas de los botones de orbe.
- `tools/luatest`: carga el addon en Lua 5.1 con funciones de WoW simuladas y lo prueba.

## Licencia y créditos

GPL-3.0-only (ver `LICENSE`).

- Usa la API de Polestar (GPL-3.0-only) en el juego; `VitrinaData.lua` se genera
  con `tools/vitrina-gen.js` a partir de Polestar_ItemDB y Polestar_esMX.
- Las bestias domables (`tools/tame.tsv`) salen de la base de datos de cmangos classic-db
  (`creature_template`), cruzadas con las ubicaciones de Polestar_QuestDB.
- Tests del addon: `cd tools/luatest && go run . ../../addon/OrbeDeDalaran`.
