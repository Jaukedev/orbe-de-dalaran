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
