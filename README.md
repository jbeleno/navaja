# Navaja

![macOS 14.2+](https://img.shields.io/badge/macOS-14.2+-000000?logo=apple&logoColor=white)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)

El notch del Mac, convertido en algo útil: música, recordatorios, archivos a mano, batería, red y una
mascota que baila. Y en la barra de menú, historial del portapapeles, capturas con OCR y una bóveda cifrada.

![El notch de Navaja cambiando de pestaña](docs/img/notch.webp)

## Qué hace

| | |
|---|---|
| **Notch** | Ocho pestañas: Música, Recordatorios, Estante, Espejo, Energía, Red, Mac y Navaja. En pantallas sin notch sale una pestaña arriba al centro |
| **Portapapeles** | Hasta 1000 elementos con fijados, filtros y un buscador que también lee el texto de las imágenes. Lo que un gestor de contraseñas marca como oculto no se guarda |
| **Capturas** | Área, ventana o pantalla, con editor para recortar, copiar el texto (OCR) y sacar colores |
| **Bóveda** | Contraseñas, notas y tablas cifradas con AES-256-GCM. Se abre con Touch ID y guarda copia en iCloud Drive |
| **Mantener despierto** | Por un rato o hasta que lo apagues, también con la tapa cerrada |
| **Atajos** | Toca ⌘ y, a la segunda, mantenla: salen los de la app que tienes delante |
| **Monitor externo** | Las teclas de brillo del Mac también suben y bajan el suyo |

El detalle de cada parte está en la [guía](docs/guia.md).

## Instalar

Necesitas macOS 14.2 o posterior y un Mac con chip de Apple (M1 en adelante).

### Descargarla hecha
1. Baja `Navaja-<versión>.zip` de [Releases](https://github.com/jbeleno/navaja/releases/latest) y ábrelo.
2. Arrastra **Navaja** a **Aplicaciones** y ábrela.
3. macOS dirá que no puede comprobar quién la hizo, porque no está notarizada por Apple. Ve a
   **Ajustes del Sistema → Privacidad y seguridad**, baja hasta el aviso de Navaja y pulsa **Abrir igualmente**.
4. Pasa el ratón por el notch: si se abre, ya está.

### Compilarla tú
Necesitas Xcode 27, que es con el que está probada.
```bash
git clone https://github.com/jbeleno/navaja.git
cd navaja
./build.sh install    # la compila, la copia a Aplicaciones y la abre
```
Si tienes un certificado de Apple Development (vale el gratuito), úsalo: sin él, macOS te vuelve a
pedir los permisos cada vez que compilas.
```bash
security find-identity -v -p codesigning                                # los que tienes
NAVAJA_SIGN_IDENTITY="Apple Development: …" ./build.sh install
```

### Permisos
macOS los pide la primera vez que hacen falta. Si dices que no, solo deja de ir esa parte.

| Permiso | Para qué |
|---|---|
| Accesibilidad | Atajos con ⌘, pegar directo con ⌥⏎ y las teclas de brillo del monitor |
| Grabación de pantalla | Capturas y OCR |
| Automatización | Ver y controlar lo que suena en Spotify o Música |
| Recordatorios | Ver los de hoy, marcarlos y apuntar nuevos |
| Cámara | El Espejo; solo se enciende mientras miras esa pestaña |
| Audio del sistema | Que la mascota baile al ritmo. No se graba nada |

### Si algo no va
- **Actualicé y los atajos o las capturas dejaron de ir:** en Privacidad y seguridad, quita Navaja de
  Accesibilidad y de Grabación de pantalla y vuelve a añadirla.
- **Un atajo no responde:** seguramente lo usa otra app. Cierra la otra y reinicia Navaja.
- **El brillo no cambia en el monitor:** activa DDC/CI en el menú del propio monitor.
- **Quitarla del todo:** sal desde el icono de la barra y borra la app y
  `~/Library/Application Support/Navaja`. Ahí está también la bóveda; su copia sigue en iCloud Drive, en `Navaja/`.

## Atajos

| Atajo | Qué hace |
|---|---|
| ⌃⌥N | Abre el notch con el teclado: ← → o 1–8 cambian de pestaña y Esc cierra |
| ⌘⇧C | Historial del portapapeles: escribe para buscar, ⏎ copia, ⌥⏎ copia y pega, ⌘P fija |
| ⌘⇧2 | Capturar un área (espacio = una ventana) |
| ⌘⇧1 | Capturar la pantalla donde está el ratón |
| ⌃⌥T | Copiar el texto de un área (español e inglés) |
| ⌃⌥C | Cuentagotas: copia el HEX, o el RGB con ⌥ |
| ⌃⌥P | Bóveda |
| ⌘, ⌘ mantenida | Atajos de la app activa. Con tres toques se queda abierto, con buscador |

## Privacidad
Sin cuentas, sin analítica y sin servidor propio. Todo se queda en tu Mac, salvo la copia de la bóveda en
tu iCloud Drive. Sale a internet para la carátula de la canción, los dibujos de la mascota y la prueba
de velocidad, que solo se lanza si la pulsas.

## Desarrollo
```bash
swift test     # pruebas
./build.sh     # deja build/Navaja.app sin instalarla
```
Cómo está hecha y cómo se publica una versión: [arquitectura](docs/arquitectura.md).

## Licencia
[MIT](LICENSE): puedes usar, cambiar y compartir el código si conservas el aviso de autoría. No cubre los
personajes de la mascota: se descargan aparte y son de sus autores.
