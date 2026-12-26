# Guía de Navaja

Todo lo que hace cada parte. Para instalarla, el [README](../README.md).

## Portapapeles
⌘⇧C lo abre. Escribe para buscar: mira los textos y también lo que pone dentro de las imágenes,
sin importar tildes ni mayúsculas.

| Tecla | Qué hace |
|---|---|
| ⏎ · ⌥⏎ | Copia · copia y pega en la app de delante |
| ⌘1 … ⌘9 | Copia ese de la lista |
| ⌘P | Fija o suelta. Los fijados no se van con los límites ni al borrar el historial, y tienen su filtro |
| ⌘⌫ · ⌘Z | Borra · deshace, mientras el panel siga abierto |
| ⌃⇥ | Cambia de filtro: Todo, Fijados, Texto, Enlaces, Imágenes |
| Esc | Cierra |

Las capturas que copias también entran. Guarda hasta 1000 elementos, de
ellos 200 imágenes; se van los más antiguos. Un texto de más de 1 MB no se guarda. El texto de las
imágenes se lee en el propio Mac con Vision; el de las que ya había, poco a poco al arrancar, salvo en
«bajo consumo». Todo sobrevive a reinicios:
la lista en `~/Library/Application Support/Navaja/historial.json` y cada imagen
como PNG en `imagenes/` (nombrada por su hash, así no se duplica). Va sin cifrar. No guarda lo
que los gestores de contraseñas marcan como oculto.

## Capturas
**Editor de capturas:** al capturar no se copia ni se guarda nada. Arrastras
sobre la imagen para elegir el recorte (dentro de la selección la mueves),
⏎ recorta, ⌘Z vuelve a la original, ⌘C copia y cierra, ⌘S guarda un PNG en el
Escritorio, ⌘T copia su texto, y ⌫ o Esc la borran sin guardar nada.
**I** activa el modo Color: una lupa con los píxeles y su HEX/RGB sigue al ratón;
clic copia el HEX, ⌥clic el RGB. Los colores se dan en sRGB (las capturas Retina
vienen en Display P3 y se convierten).
«Capturar ventana» está también en el menú del icono.

## Notch
Pasa el ratón por el notch (en pantallas sin notch, por la pestaña negra de arriba
al centro) y se abre con ocho pestañas (cuatro a cada lado de la cámara). Abierto es de
cristal oscuro: negro arriba, donde se funde con el recorte, y hacia abajo se ve
desenfocado lo que hay detrás (`NotchGlass`). Cuánto tapa se ajusta con la barra «Opacidad»
de la pestaña Navaja; doble clic en ella la deja como venía. Con «Aumentar contraste» de macOS no hay
cristal. Colores y tamaños de letra, en `NotchStyle`.

**Con el teclado:** ⌃⌥N lo abre en la pantalla del ratón. ← → o 1–8 cambian de pestaña, en Música, espacio la
pausa, ⏎ en Recordatorios apunta uno y Esc, ⌃⌥N otra vez o un clic fuera lo cierran. El teclado
vuelve a la app en la que estabas. Con «Navegación por teclado» de macOS, espacio e intro pulsan el botón
que tenga el foco.
- **Música**: lo que suena en Spotify o Música, en grande (carátula, progreso, ⏮ ⏯ ⏭).
- **Recordatorios**: los de hoy y atrasados. Se ven cuatro; si hay más, arriba dice cuántos y salen
  bajando. Clic en el círculo = hecho; se queda tachado 4 s por si fue sin querer, y otro clic lo
  devuelve. Abajo se apuntan nuevos en la lista de siempre, con la fecha en palabras al principio o al
  final: «llamar al banco mañana 9:30», «el viernes reunión», «sacar la ropa en 20 minutos», «dentista 4
  de enero», «sacar la basura esta noche». A la derecha se ve qué fecha ha entendido. Con hora, avisa;
  sin fecha, es para hoy.
- **Estante**: arrastra archivos al notch y se quedan ahí; arrástralos fuera para
  usarlos, doble clic los abre y con clic derecho se muestran en el Finder. Guarda la ruta, no una
  copia. Los de un disco desconectado vuelven al conectarlo.
- **Espejo**: la cámara frontal como un espejo; solo se enciende mientras miras la pestaña.
- **Energía**: batería (%, enchufado o no, cuánto queda) y «mantener despierto» con un
  botón por duración.
- **Red**: Wi-Fi, cable o **datos del iPhone** (macOS marca esa conexión como cara),
  lo gastado en esta conexión y el tráfico de ahora. «Medir velocidad» lanza
  `networkQuality` de macOS (≈20 s) solo al pulsarlo; con datos del iPhone pide
  confirmación y luego dice cuánto gastó la prueba.
- **Mac**: CPU (con la gráfica de los últimos 2 min), memoria usada, presión y swap,
  temperatura del chip, batería y SSD (y si macOS lo está frenando por calor), las tres
  apps que más CPU gastan (sumando sus procesos auxiliares), disco libre y cuánto lleva
  encendido. Solo mide mientras miras la pestaña. La temperatura sale de los sensores
  HID de Apple con las funciones de IOKit sin cabecera que usa Stats: no hay API pública.
- **Navaja**: capturar área/pantalla/texto, historial, bóveda y lo último copiado.

**Avisos desde un script:** cualquier script puede enseñar un aviso en el notch abriendo
`navaja://aviso?texto=…&tipo=caida|rojo|vuelve`: `caida` sale en rojo 8 s, `rojo` en naranja 5 s y
`vuelve` en verde 5 s, o algo más si el texto es largo. Caben dos líneas, unas 110 letras. El texto va
codificado con `%20`, no con `+`:
```bash
open -g "navaja://aviso?texto=La%20web%20no%20responde&tipo=caida"
```

**Mascota:** vive a la derecha del notch, también con él abierto (entre la cámara y los iconos).
Unos 125 personajes de serie: Pokémon, Dragon Ball, Naruto, One Piece, Jujutsu Kaisen, Kimetsu no
Yaiba, más anime, memes, pelis y videojuegos. Se maneja con clic derecho sobre ella o en
«Mascota del notch» del menú. Si no puede descargar un personaje sale una carita, y lo sigue intentando.
- **Cada hora, otro** (modo por defecto): a cada hora en punto sale uno al azar y recorre sus
  formas dentro de esa hora (Goku niño → Goku → Super Saiyan → Blue). Va por el reloj: al
  reabrir Navaja sigue el mismo, y salen todos antes de repetir. En «Quiénes pueden salir»
  se quitan grupos enteros.
- **Buscar otro por nombre**: cualquier Pokémon y los más de 5.000 de la galería Petdex.
- **Añadir un GIF**: enlace de Giphy, de Tenor o del propio .gif, o un archivo. Se guardan en
  `Application Support/Navaja/mis-gifs/`. Los que no tienen transparencia salen con las
  esquinas redondeadas.
- **Con uno fijo, sube de nivel** con lo que haces: cada cosa copiada (+1), cada canción (+4),
  cada minuto usando el Mac (+1), guardar una captura (+3), ganar una pelea (+5) y las caricias
  (clic, +1 cada 10 s). 100 XP por nivel; cambia de forma en el 8, el 20 y, si tiene cuatro,
  el 32 (en el 12 si solo tiene dos). Cada personaje guarda su experiencia.
- **Sin música, desfila o se pelea**: cruza por detrás de la cámara con dos amigos, o entra un
  rival de su grupo por la izquierda, chocan y uno acaba fuera (gana tres de cada cuatro).
- **Con música, baila** al ritmo real: un tap de Core Audio mide la energía de los graves
  (macOS pide «grabar el audio del sistema»; no se graba ni guarda nada). Si no oye nada,
  bota a 120 por minuto.
- Se gira hacia el ratón, saluda si pasas por encima, se ríe si le haces clic, toma café
  con «mantener despierto», suda si el Mac se calienta, se cansa con poca batería, se
  duerme a los 4 min sin uso y reacciona a los avisos (corazones al copiar, susto con una caída).
- Los Pokémon son los sprites de Showdown del repo público de PokeAPI; los demás, hojas de
  Petdex (petdex.dev, dibujos de aficionados: reposo, correr, saludar, saltar y caerse) y
  loros de cultofthepartyparrot.com. Se descargan al salir por primera vez a
  `Application Support/Navaja/` (uso personal, no van en este repo).
- Todo es Core Animation (lo dibuja el servidor de ventanas): nada en bucle en la app. Con «Reducir
  movimiento» se queda quieta y no pasea ni pelea.
- Pruebas: `open -g "navaja://mascota?reaccion=love"`, `…?xp=500`, `…?paseo=1`, `…?pelea=1`.
  `NAVAJA_RENDER=<carpeta> swift test --filter CharacterTests` pinta el catálogo y una pelea.

Cerrado, si suena música, la carátula sale a la izquierda y la mascota baila a la derecha.
Se activa/desactiva en el menú del icono. La música va por AppleScript (no por la
API privada MediaRemote que usan Alcove y Boring Notch, cerrada desde macOS 15.4):
solo Spotify y Música.

## Brillo del monitor externo
Con el ratón en el monitor externo, las teclas de brillo del Mac suben y bajan **su**
brillo por DDC/CI (`IOAVService`, como m1ddc y MonitorControl), en 16 pasos, y su pestaña
del notch enseña el nivel. Con el ratón en la pantalla del Mac, macOS las maneja como
siempre. Hay monitores que obedecen pero al leer devuelven el valor viejo, así que Navaja
recuerda el último. Si un monitor no responde: activar DDC/CI en su menú.

## Mantener despierto
Menú del icono → **Mantener despierto** → 30 min, 1 h, 2 h o hasta que lo apagues
(o la pestaña Energía del notch). Mientras está activo ni la
pantalla ni el Mac se duermen por inactividad, y el icono de la barra pasa a ser
una taza. Usa la misma orden de macOS que un vídeo a pantalla completa; si Navaja
se cierra, se retira sola.
**Tapa cerrada** (pestaña Energía o el menú, pide confirmación): sigue despierto también
con el MacBook cerrado, y al cerrarlo apaga la pantalla si no hay un monitor conectado.
Se apaga solo al 20 % de batería o si el Mac se calienta estando cerrado. macOS no retira
esa orden si Navaja muere de golpe, así que un segundo proceso de Navaja (`--vigila-tapa`)
espera sin gastar y la retira. Al volver, Energía dice si aguantó o si macOS lo durmió.
Viene apagado y nunca se enciende solo. Opción «Mientras esté enchufado» (se
apaga al desenchufar) y, con batería, se apaga solo al 15 % (por debajo no se deja encender). El menú y
la cabecera del notch muestran si estás enchufado, el % y cuánto queda.
**Apagar pantalla** (pestaña Energía o el menú): apaga la pantalla y la luz del
teclado pero el Mac sigue despierto (activa «mantener despierto» si no lo estaba).
Se vuelve con el ratón o una tecla.

## Bóveda
- **Cifrada** con tu contraseña maestra: PBKDF2-SHA256 (600 000 vueltas) para sacar
  la clave y AES-256-GCM para los datos. Sin la contraseña no se puede leer, ni aquí
  ni en las copias. Si la olvidas, no hay recuperación.
- **Touch ID**: tras abrirla una vez con la contraseña, la clave queda en el llavero
  del Mac cerrada con el Secure Enclave: el chip solo la abre con tu huella o la
  contraseña del Mac.
- **Se bloquea sola** a los 5 minutos sin usarla (con el panel abierto o cerrado) y al
  dormir o bloquear el Mac. Una ficha a medias no se pierde: sigue ahí al volver a abrirla.
- **Copiar**: lo copiado se marca como oculto (no entra en el historial) y las
  contraseñas se borran del portapapeles a los 45 s, o al salir de Navaja. Lo que copies
  seleccionando texto, también; lo que cortes se marca pero no se borra, porque ya no está en la ficha.
- **Copias en iCloud Drive** (`iCloud Drive/Navaja/`): `boveda.navaja` se actualiza
  en cada cambio y `copias/boveda-AAAA-MM-DD.navaja` guarda una por día (las 15 últimas).
  En un Mac nuevo, Navaja encuentra la copia de iCloud y la abre con tu contraseña. Después cada Mac
  sigue con la suya: no se juntan. Si al guardar hay en iCloud otra versión, la aparta como
  `copias/otra-boveda-….navaja` y lo dice.
- **Notas por bloques**: texto, listas y tablas, creados con botones (sin escribir
  formatos). Al ver la ficha, **clic** en un elemento de lista lo copia y **doble clic**
  en una celda de tabla copia esa celda; cada bloque tiene «copiar todo». «Pegar tabla»
  crea una tabla con lo copiado en Excel, Numbers o Google Sheets.
- **Copia legible** (botón en la bóveda): guarda `iCloud Drive/Navaja/Bóveda (sin cifrar).html`
  solo cuando la pulsas. Se abre en el iPhone desde Archivos. Va **sin cifrar**: quien
  entre en tu iCloud la puede leer. Abajo en la bóveda pone hace cuánto se hizo.
- Local: `~/Library/Application Support/Navaja/boveda.navaja`.
