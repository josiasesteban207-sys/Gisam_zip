# Auditoría de assets GISAM

Auditoría de `mobile/assets.zip` realizada el 25 de noviembre de 2026. Se inspeccionaron los 65 elementos del ZIP: 39 imágenes, 17 entradas de directorio, 8 marcadores `.gitkeep` y un README. Todas las imágenes se decodificaron para leer dimensiones y formato; las 15 poses del gato se revisaron como secuencias y no como spritesheets.

## Resumen

- 22 PNG y 17 JPG; no hay GIF, WebP, SVG ni otros formatos de imagen.
- No hay spritesheet consolidado. Las animaciones son secuencias PNG individuales ordenadas por `theme 1`, `theme 2`, etc.
- Los 15 frames del gato tienen canal alfa y tamaños entre 66 × 76 y 81 × 89 px. Las diferencias de lienzo se preservan con `BoxFit.contain`.
- No se encontraron grupos de imágenes duplicadas por SHA-256 dentro del ZIP.
- Las 39 imágenes del ZIP ya existen en `mobile/assets` con la misma ruta relativa y contenido SHA-256. No fue necesario copiar ni reemplazar recursos.
- La ruta del código conserva mayúscula (`Gato`), tilde (`baño`), espacios y el espacio previo a `.png` en `theme 3 .png`. Se declaran explícitamente los cuatro directorios de secuencias en `pubspec.yaml`.

## Resultado del rediseño

## Integración y estado tras el rediseño

- Michi tiene secuencias aprovechables de reposo (4 frames), caminar (3), comer (4) y baño (4). No hay frames originales para dormir, jugar, alegría, tristeza ni celebración; la interfaz no simula esas secuencias. Dormir queda desactivado y jugar mantiene únicamente su indicador temporal.
- Se agregó un coordinador reutilizable de estados con prioridad para acciones del usuario, encolado de una segunda acción y paseos espontáneos espaciados. Las secuencias de acción duran según sus frames y velocidad configurada.
- El reposo recorre la secuencia una vez y toma una pausa aleatoria antes de repetirla; caminar se mantiene en ciclo mientras dura el paseo. Los movimientos del parque se interpolan y el animal queda anclado al suelo.
- Al salir de la pantalla o pausar la app se detiene el paseo espontáneo. Los controladores y temporizadores se liberan al destruirse sus widgets/servicios.
- Las barras de comida, aseo y juego siguen siendo contadores temporales de la visita, sin persistencia ni conexión a necesidades del perfil.
- Se agregaron pruebas del cambio de prioridad, cola de acciones y rechazo de acciones sin animación.

Validación del rediseño (25 de noviembre de 2026): `flutter pub get`, `flutter analyze` (sin incidencias), `flutter test` (14 pruebas aprobadas) y `flutter build apk --debug` completados. Gradle mostró avisos de compatibilidad futura de `mobile_scanner` con el plugin de Kotlin; la compilación terminó correctamente. No había dispositivo Android/emulador conectado. La ejecución visual de escritorio abrió la pantalla de inicio de sesión y no se contaba con una sesión de prueba para entrar al parque; por eso no se afirma una inspección visual final de los paseos dentro de la aplicación.

## Secuencias disponibles

| Animal | Acción | Frames | Archivos | Dimensiones (px) | Resultado |
|---|---|---:|---|---|---|
| Michi, gato | `idle` | 4 | `Gato/idle/theme 1.png` a `theme 4.png` | 79×89, 77×89, 71×87, 68×85 | Disponible |
| Michi, gato | `walk` | 3 | `Gato/Caminata/theme 1.png` a `theme 3.png` | 80×85, 76×82, 74×83 | Disponible |
| Michi, gato | `eat` | 4 | `Gato/comer/theme 1.png` a `theme 4.png` | 81×83, 77×83, 72×83, 66×83 | Disponible |
| Michi, gato | `bath` | 4 | `Gato/baño/theme 1.png` a `theme 4.png`; el tercer archivo se llama literalmente `theme 3 .png` | 76×76, 74×76, 69×76, 70×76 | Disponible |
| Michi, gato | `sleep` | 0 | No hay secuencia de sueño | — | No disponible; requiere frames originales |
| Michi, gato | `play` | 0 | No hay secuencia de juego | — | No disponible; requiere frames originales |
| Michi, gato | `happy` / `sad` | 0 | No hay expresiones dedicadas | — | No disponible; requiere frames originales |

El código no asigna los frames de reposo a sueño, juego, felicidad o tristeza. El gesto `celebrate` tampoco tiene secuencia propia, así que no produce una animación falsa. Las velocidades por frame son configurables en el modelo de mascota. Reposo recorre una secuencia y descansa varios segundos antes de repetir; caminata se repite mientras dura el paseo; comer y baño reproducen una vez. `AnimationController` se libera al desmontar el widget y respeta el `TickerMode` de Flutter.

## Inventario completo de imágenes

Las rutas siguientes son relativas al directorio `assets/` dentro de `assets.zip` y `mobile/assets`. “Alfa” indica que el PNG fue decodificado en un formato con canal alfa; los JPG no tienen transparencia.

### PNG

| Ruta | Dimensiones | Alfa | Función observada |
|---|---:|---|---|
| `app_icon.png` | 1254×1254 | No | Icono de la aplicación |
| `themes/inicio/Arbol.png` | 209×217 | Sí | Árbol de inicio |
| `themes/inicio/Inicio.png` | 328×283 | No | Ilustración de inicio |
| `themes/inicio/Logo-inicia.png` | 218×218 | Sí | Logo GISAM |
| `themes/pets/fondos_paisaje/paisaje-1.png` | 704×1521 | No | Fondo vertical del parque; se recorta proporcionalmente para el escenario |
| `themes/pets/Pets.png` | 376×335 | No | Icono/sección de mascotas |
| `themes/tienda/tienda.png` | 355×281 | No | Ilustración de tienda |
| `themes/pets/mascotas/Gato/idle/theme 1.png` | 79×89 | Sí | Michi, reposo, frame 1 |
| `themes/pets/mascotas/Gato/idle/theme 2.png` | 77×89 | Sí | Michi, reposo, frame 2 |
| `themes/pets/mascotas/Gato/idle/theme 3.png` | 71×87 | Sí | Michi, reposo, frame 3 |
| `themes/pets/mascotas/Gato/idle/theme 4.png` | 68×85 | Sí | Michi, reposo, frame 4 |
| `themes/pets/mascotas/Gato/Caminata/theme 1.png` | 80×85 | Sí | Michi, caminata, frame 1 |
| `themes/pets/mascotas/Gato/Caminata/theme 2.png` | 76×82 | Sí | Michi, caminata, frame 2 |
| `themes/pets/mascotas/Gato/Caminata/theme 3.png` | 74×83 | Sí | Michi, caminata, frame 3 |
| `themes/pets/mascotas/Gato/comer/theme 1.png` | 81×83 | Sí | Michi, comer, frame 1 |
| `themes/pets/mascotas/Gato/comer/theme 2.png` | 77×83 | Sí | Michi, comer, frame 2 |
| `themes/pets/mascotas/Gato/comer/theme 3.png` | 72×83 | Sí | Michi, comer, frame 3 |
| `themes/pets/mascotas/Gato/comer/theme 4.png` | 66×83 | Sí | Michi, comer, frame 4 |
| `themes/pets/mascotas/Gato/baño/theme 1.png` | 76×76 | Sí | Michi, baño, frame 1 |
| `themes/pets/mascotas/Gato/baño/theme 2.png` | 74×76 | Sí | Michi, baño, frame 2 |
| `themes/pets/mascotas/Gato/baño/theme 3 .png` | 69×76 | Sí | Michi, baño, frame 3; el espacio antes de `.png` es parte del nombre |
| `themes/pets/mascotas/Gato/baño/theme 4.png` | 70×76 | Sí | Michi, baño, frame 4 |

### JPG

| Ruta | Dimensiones | Función observada / clasificación por carpeta |
|---|---:|---|
| `themes/84942ba1-cfce-43b6-a48f-0bd3d815dda2.jpg` | 461×393 | Ilustración temática; nombre no descriptivo |
| `themes/9c09657b-c903-43fd-80b9-d90cc00a832e.jpg` | 1254×1254 | Imagen temática; nombre no descriptivo |
| `themes/ajustes/Ajustes.jpg` | 736×736 | Ajustes |
| `themes/comunidad/Amigos.jpg` | 1080×1080 | Amigos/comunidad |
| `themes/ia/Chat-bot.jpg` | 1200×1200 | Chatbot |
| `themes/inicio/Arbol.jpg` | 1230×1279 | Ilustración de árbol |
| `themes/Menu.jpg` | 214×201 | Menú |
| `themes/musica/Spotify.jpg` | 736×736 | Música/Spotify |
| `themes/perfil/Perfil.jpg` | 205×218 | Perfil |
| `themes/theme 1.jpg` | 434×587 | Fondo/tema visual 1 |
| `themes/theme 2.jpg` | 424×583 | Fondo/tema visual 2 |
| `themes/theme 3.jpg` | 436×582 | Fondo/tema visual 3 |
| `themes/theme 4.jpg` | 420×591 | Fondo/tema visual 4 |
| `themes/theme 5.jpg` | 428×594 | Fondo/tema visual 5 |
| `themes/theme 6.jpg` | 441×584 | Fondo/tema visual 6 |
| `themes/Theme 7.jpg` | 740×1600 | Fondo/tema visual 7 |
| `themes/Theme 8.jpg` | 740×1600 | Fondo/tema visual 8 |

## Integración realizada

- Se mantuvieron todos los recursos originales; no se borró ni reemplazó ninguna imagen.
- `pubspec.yaml` registra el icono de mascotas, el paisaje y las carpetas exactas de secuencias del gato.
- `GisamPetOption` declara únicamente las secuencias disponibles; `sleep`, `play`, `happy`, `sad` y `celebrate` quedan sin frames hasta que existan recursos originales.
- `GisamPetSprite` usa duración configurable por frame, escala con `BoxFit.contain`, alinea al borde inferior para estabilizar las patas y libera el controlador.
- El catálogo actual contiene a Michi. El ZIP no contiene recursos de búho; no se inventó ni se reintrodujo una mascota sin sprites presentes.
- Se extendieron las pruebas para cargar las rutas con mayúsculas, espacios y tilde, y comprobar acciones disponibles/faltantes.

## Validación

- `flutter pub get`: completado. Informa que hay 34 paquetes con versiones nuevas fuera de los límites actuales; no se actualizaron las dependencias.
- `flutter analyze`: sin problemas.
- `flutter test`: 12 pruebas aprobadas.
- Comprobación visual: la aplicación Flutter se abrió en Windows; el parque mostró el paisaje y a Michi sin deformar. No había emulador Android conectado, así que la vista en Android no se pudo inspeccionar en un dispositivo.
- `flutter build apk --debug`: compilación Android aprobada (`mobile/build/app/outputs/flutter-apk/app-debug.apk`). Gradle mostró un aviso preventivo sobre el uso de Kotlin Gradle Plugin de `mobile_scanner`; no bloqueó la compilación.
- Las secuencias individuales se revisaron visualmente como frames. No se midieron FPS ni RAM en un Android físico.

## Contenido del ZIP de entrega

El ZIP incluye el código fuente, recursos originales, `mobile/assets.zip`, los manifiestos de dependencias y este inventario. Omite archivos locales que pueden contener datos de usuario o secretos (`backend/.env`, bases de datos locales) y cachés/artefactos regenerables de compilación. Las dependencias y assets se regeneran con `flutter pub get`.
