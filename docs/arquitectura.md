# Cómo está hecha

SwiftUI y AppKit en un solo ejecutable de SwiftPM, en modo Swift 6 y sin dependencias de terceros.

| Carpeta (`Sources/Navaja`) | Qué hay |
|---|---|
| `App` | Arranque, atajos globales y menú del icono |
| `Clipboard` | Historial: `ClipboardHistory` mira `changeCount` cada 0,5 s y `ClipStore` lo guarda en disco |
| `Capture` | Capturas con el `screencapture` de macOS, editor, cuentagotas y OCR con Vision |
| `Shortcuts` | Atajos de la app activa, leídos de su barra de menús con Accesibilidad |
| `Vault` | Bóveda: cifrado, llavero, Touch ID, copias y exportación |
| `Notch` | Ventana del notch, una carpeta por pestaña, y la mascota |
| `Awake` | Mantener despierto, tapa cerrada y batería |
| `Shared` | Paneles, avisos, permisos y brillo del monitor externo |

## Cómo encaja
```mermaid
flowchart TD
    App[AppDelegate: crea todo una vez] --> Paneles[Paneles: historial, bóveda, atajos, editor]
    App --> Centro[NotchCenter: un notch por pantalla]
    Centro --> Ventana[NotchWindowController: abrir, cerrar, teclado]
    Ventana --> Vistas[Vistas de cada pestaña]
    Ventana --> Actividad[TabActivity: qué está midiendo]
    Vistas --> Servicios
    Actividad --> Servicios[NotchServices: música, recordatorios, red, Mac, cámara]
    Paneles --> Datos[ClipboardHistory · VaultSession]
    Datos --> Disco[ClipStore · VaultStore]
```
- **Una vista no lee del sistema.** Pinta lo que publica su servicio (`ObservableObject`) y le pide cosas.
- **Lo que gasta tiene un solo interruptor.** `TabActivity` enciende la cámara y las medidas de la
  pestaña que se ve y apaga el resto. No lo hace cada vista porque SwiftUI no siempre avisa al
  reaparecer a mitad del cierre, y con dos pantallas cerrar un notch pararía lo del otro.
- **Lo de fuera entra por el `init`**: carpetas, portapapeles, reloj, batería, Recordatorios. Así las
  pruebas no tocan nada de quien las corre. Solo hay protocolo donde hay dos versiones de verdad
  (`ReminderBook`, `VaultKeyKeeper`).
- **Las decisiones con casos son tipos sin efectos**, con sus pruebas: `ClipIndex` y `ClipFilter`,
  `ReminderPhrase`, `NotchKey`, `CommandTaps`, `AwakeLimits`, `MascotConditions`, `MascotCommand`.
- **Lo lento va fuera del hilo principal**: PBKDF2, convertir a PNG, leer el texto de una imagen, medir el
  Mac y AppleScript.

## Datos
Todo en `~/Library/Application Support/Navaja/`, sin base de datos: son pocos elementos y se leen enteros
al arrancar.

```mermaid
erDiagram
    HISTORIAL ||--o{ CLIP : "historial.json"
    CLIP |o--o| IMAGEN : "imageFile"
    SOBRE ||--o{ FICHA : "boveda.navaja, cifrado"
    FICHA ||--o{ BLOQUE : blocks
    ESTANTE ||--o{ RUTA : "estante.json"
    CLIP {
        uuid id
        string kind "text | image"
        string text "solo texto, hasta 1 MB"
        string imageFile "solo imagen"
        date date
        date pinnedAt "opcional"
        string recognizedText "opcional; vacío = sin texto"
    }
    IMAGEN {
        string nombre "sha256 del PNG"
        bytes png "imagenes/"
    }
    SOBRE {
        int version "1"
        string kdf "pbkdf2-sha256"
        int iterations "600000"
        bytes salt "16"
        bytes box "AES-256-GCM"
    }
    FICHA {
        uuid id
        string title
        string link
        string username
        string password
        date updatedAt
    }
    BLOQUE {
        uuid id
        string kind "text | list | table"
        string title
        string text
        list items
        table rows
    }
    RUTA {
        string path
    }
```

| Fichero | Límite | Si está dañado |
|---|---|---|
| `historial.json` | 1000 elementos y 200 imágenes, sin contar los fijados | Se aparta como `historial-dañado-….json` hasta que borres el historial. Se conserva lo que se entienda y las imágenes de la carpeta |
| `imagenes/` | Las que usa el historial; las demás se borran al arrancar | No se muestra |
| `boveda.navaja` | Sin límite; 15 copias diarias en iCloud Drive, y la de otro Mac se aparta antes de pisarla | Se abre la copia de iCloud y, al guardar, el fichero dañado se aparta como `boveda-ilegible-….navaja`. Si tampoco se lee la copia, lo dice y nunca crea otra encima |
| `estante.json` | Sin límite | Empieza vacío: solo eran rutas |

- **Cada escritura es atómica**: o queda lo nuevo entero o sigue lo anterior. La bóveda, además, no se
  guarda si el fichero ya no es el que se abrió (dos Navajas a la vez): lo dice y la ficha a medias se queda.
- **Cambiar un formato.** En el historial, solo campos opcionales: así la versión anterior también lee lo
  nuevo. En la bóveda, cualquier cambio sube `version` y tiene que seguir abriendo la 1, con una prueba
  que abra un fichero escrito por la anterior (`VaultSessionTests.testOpensVaultFromVersion1`).
- **Ajustes** en `UserDefaults`: `notchEnabled`, `notch.opacidad`, `monitor.brillo` y `mascota.*` (línea,
  experiencia de cada una, grupos apagados, si pasea, si pelea y si cambia cada hora).
- **Llavero**: la clave de la bóveda, envuelta por el Secure Enclave. Nunca la contraseña.

## Decisiones
- **La música va por AppleScript**, solo Spotify y Música. MediaRemote, la API privada que lee
  cualquier reproductor, está cerrada a terceros desde macOS 15.4.
- **Dos funciones usan IOKit sin cabecera pública**: el brillo por DDC (`IOAVService`) y los sensores
  de temperatura (`IOHIDEventSystemClient`). Si Apple las cambia, dejan de funcionar esas dos y nada más.
- **La mascota es Core Animation**: la dibuja el servidor de ventanas y la app no gasta en bucle.
- **Los personajes no están en el repo.** Se descargan al salir por primera vez; son de sus autores.
- **Un aviso del sistema puede llegar en cualquier hilo.** El de temperatura llega en uno de fondo:
  `BackgroundNoticeTests` comprueba que no cierra la app.

## Pruebas
```bash
swift test                                                  # todas, sin tocar tus datos
swift test --enable-code-coverage                           # y cuánto cubren
NAVAJA_RENDER=/ruta swift test --filter NotchRenderTests    # fotos del notch con datos inventados
NAVAJA_RENDER=/ruta swift test --filter CharacterTests      # el catálogo de la mascota y una pelea
swift scripts/make-icon.swift                               # regenera Resources/AppIcon.icns
```
El CI de GitHub solo se lanza a mano (Actions → CI → Run workflow). Antes de fusionar, lo mismo aquí:
```bash
swift build --build-tests -Xswiftc -warnings-as-errors && swift test --skip-build
./build.sh && codesign --verify --strict build/Navaja.app
```
Las fotos necesitan la pantalla desbloqueada y que la terminal tenga permiso de Grabación de pantalla. Con
`NAVAJA_SIN_PERSONAJE=1` sale la carita en vez de un personaje: así se hacen las del README.

Al escribir una: nunca `SystemReminders`, `VaultKeychain`, `VaultStore.standard` ni `startLidMode()`, que
tocan los recordatorios, el llavero, la bóveda y el reposo reales del Mac. Y `eventually { … }` en vez de
esperar un tiempo fijo.

## Publicar una versión
1. Sube `CFBundleShortVersionString` en `Resources/Info.plist`.
2. `./scripts/release.sh` deja el zip y su SHA-256 en `dist/` y escribe el comando para publicarlo.

Con un certificado «Developer ID Application» y un perfil de `notarytool`, el mismo script lo
notariza y se abre en cualquier Mac sin avisos. Las variables están en la cabecera del script.
