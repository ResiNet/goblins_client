# goblins_client (Flutter)

Cliente no oficial para Goblin's Gambit con **reconexión automática**. Código sin compilar
todavía: es un esqueleto basado en `PROTOCOL.md`.

## Puesta en marcha
```bash
flutter create goblins_client --platforms=android,ios
cd goblins_client
# copia lib/, test/, pubspec.yaml, PROTOCOL.md de este paquete sobre el proyecto
flutter pub get
flutter analyze
flutter test        # prueba la lógica de rejoin con un transporte simulado
flutter run
```
Android: añade en `android/app/src/main/AndroidManifest.xml`, antes de `<application>`:
`<uses-permission android:name="android.permission.INTERNET"/>`
(`flutter create` solo lo incluye en debug).

## Arquitectura
- `protocol/` — nombres de evento y modelos tolerantes (`room:update`, `game:you`).
- `transport/` — `GameTransport` (interfaz), `SocketIoTransport` (real), `MockTransport`.
- `session/` — guarda `code + playerId` de forma segura para poder reentrar.
- `game/game_controller.dart` — estado + **`room:rejoin` en cada reconexión**,
  `game:activity` cada 3 s en primer plano, reintento al volver la red o la app.
- `ui/` — pantallas mínimas (inicio y sala) con banner de "reconectando".

## Si algo no compila
- `onAny` exige `socket_io_client` ≥ 2.0. Si el callback tiene otra firma, ajústalo en
  `socketio_transport.dart` (es el único sitio que toca la librería).
- Las versiones de `pubspec.yaml` pueden estar desfasadas: `flutter pub upgrade`.

## Imágenes (assets) — opcionales
Incluidas ya: las 17 cartas en `assets/cards/*.webp` (820×1113, esquinas transparentes). Falta
`testify` (aún sin imagen: usa icono) y `back` (dorso).
La app funciona sin ninguna imagen (dibuja iconos y colores). Para personalizarla, copia
archivos con estos nombres (png/webp/jpg) y reinicia con `flutter run`:

| Carpeta | Archivos |
|---|---|
| `assets/cards/` | `<idCarta>.png`: accuse, remove, cloak, dagger, dragon, council, draw, gold-chest, gold-coins, robin-hood, testify, reveal, extra-life, king, wizard · `back.png` = dorso |
| `assets/avatars/` | `1.png` … `16.png` (número = `avatarId`; cambia `GameAssets.avatarCount` si hay más) |
| `assets/roles/` | `hero.png`, `goblin.png` |
| `assets/coins/` | `gold.png` |
| `assets/ui/` | `commonwealth.png` (bote), `dragon.png`, `shield.png`, `cloak.png`, `accusation.png`, `skull.png` |
| `assets/backgrounds/` | `day.png`, `night.png`, `table.png` |

Las rutas están centralizadas en `lib/assets/game_assets.dart`. Para una carta nueva basta
añadirla en `lib/data/card_catalog.dart` (nombre, icono, tipo de objetivo) y poner su imagen.
Usa solo imágenes propias o con permiso de los creadores del juego.

## Trivia de noche
Los héroes responden una trivia cuyas preguntas están en el cliente web (no se copian).
Pon las tuyas en `assets/data/trivia.json` (`{q, options[], answer}`); la app envía si TU
respuesta fue correcta. Sin preguntas, ofrece "Omitir" (cuenta como fallo).

## Pantalla de carga
`lib/ui/splash_page.dart`: muestra "Hdeste70 no es goblin" 5 s antes de abrir la app (cambia
`text` o `duration` en `main.dart`). Imagen opcional: `assets/ui/splash.png`.

## Votación del Consejo y roles vistos
- Durante la votación, cada jugador muestra una insignia `xN` con los votos que recibe
  (se calcula de `pendingVote.votes`, que el servidor envía a todos).
- Icono de facción junto al nombre: **público** cuando el rol ya está revelado para todos
  (Testificar o eliminación) y **privado** (con un ojo) cuando lo has visto TÚ con Revelar.
  El servidor solo envía el resultado de Revelar a quien juega la carta.

## iOS
Ver `.github/workflows/ios-build.yml`: compila un .ipa sin firmar en un Mac de GitHub Actions.

## Escanear QR (Android/iOS)
En la pantalla de inicio, "Escanear QR de la TV" abre la cámara, lee el QR del TV Display, extrae
el código de sala (`lib/qr/join_qr.dart`) y te une con tu nombre. Requiere
`flutter pub add mobile_scanner`, el permiso de cámara en Android (`CAMERA` en AndroidManifest)
y `NSCameraUsageDescription` en `ios/Runner/Info.plist`.

## Avatares
Copia las imágenes en `assets/avatars/` con nombre `1.png`, `2.png`... (o usa
`scripts/preparar_avatares.ps1 -Origen "carpeta"` para renombrarlas). El selector del lobby
ofrece tantos avatares como archivos numerados encuentre.

## Actualizaciones (solo Android)
Al arrancar, la pantalla de carga consulta `UpdateConfig.versionUrl` (un JSON como `version.json`).
Si su `build` es mayor que el instalado, ofrece descargar el APK (obligatorio si `force` es true o
tu build < `minBuild`). Sin internet no bloquea nada. Requiere
`flutter pub add package_info_plus url_launcher`. Para publicar una versión:
1. Sube el número de build en `pubspec.yaml` (`version: 0.2.0+2`; lo que va tras el `+`).
2. Compila `flutter build apk --release` con LA MISMA clave de firma de siempre.
3. Sube el APK a una Release de GitHub y actualiza `version.json` (`build`, `version`, `apkUrl`).

## Interfaz de la partida
Franja fija con el estado del turno (y "Terminar turno"), pestañas Mesa/Registro/Chat de goblins y la
mano siempre visible abajo. Para jugar: toca la carta → toca al jugador objetivo → confirma.
Mantén pulsada una carta para verla en grande con su descripción y coste. Los jugadores se ven en
tarjetas de 2-3 columnas con acusaciones como puntos. Vibra al empezar tu turno.
