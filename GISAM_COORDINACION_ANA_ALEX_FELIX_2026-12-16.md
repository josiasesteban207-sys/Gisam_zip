# GISAM | Coordinación visual, animación e ingeniería
Fecha: 16-12-2026
Estado: diagnóstico inicial y tareas coordinadas. Este documento no modifica código ni animaciones.

## Equipo y límites de responsabilidad
- **Ana | Dirección visual y UX:** define identidad, jerarquía, composición, consistencia visual y criterios de aceptación. No cambia las animaciones de Alex por su cuenta.
- **Alex | Animación y motion:** es responsable de ciclos, estados, interpolaciones, transiciones, tiempos, efectos y comportamiento animado de mascotas/personajes. Conserva los sprites y el sistema actual salvo acuerdo explícito.
- **Félix | Ingeniería e integración:** implementa los cambios Flutter/Dart, integra las decisiones visuales de Ana y los entregables de Alex, revisa accesibilidad y ejecuta pruebas.

## Identidad visual acordada
- Verde bosque: #315C46
- Verde profundo: #244635
- Salvia: #8BA88E
- Crema: #FFF8F2
- Superficie crema: #FFFCF8
- Rosa: #E9A9B7 y rosa acento #D9799D
- Rosa es acento, no debe desplazar al verde como color principal.
- Mantener los fondos existentes, sprites originales, funcionalidades, navegación y economía.

## Diagnóstico comprobado
1. `mobile/lib/core/theme.dart` ya declara correctamente la paleta verde bosque/crema/rosa y un ThemeData Material 3. No reemplazarla sin motivo.
2. `gisam_shell.dart`, `home_page.dart` y `pets_page.dart` contienen numerosos colores hardcodeados. Hay valores rosas antiguos (por ejemplo #D92D78 y #F28AB8) que no coinciden con los tokens actuales.
3. El inicio usa una identidad visual más rosa en ciertos componentes que la paleta declarada en el tema.
4. La pantalla Animales combina verdes, rosas y superficies crema, pero necesita normalizarse con los tokens actuales.
5. Hay respaldos existentes de los archivos afectados con fecha 2026-12-16. El proyecto no tiene metadatos Git detectables; antes de editar, crear copias fechadas y verificar que se puedan leer.
6. Los previews PNG encontrados son archivos de evidencia anteriores. No se consideran capturas de la versión ejecutándose hoy.

## Trabajo para Félix
- Centralizar estilos de shell, inicio y mascotas en GisamTheme/ColorScheme; eliminar solo duplicaciones visuales, no lógica.
- Sustituir rosas antiguos por tokens actuales según jerarquía: verde primario, crema para superficies, salvia secundaria y rosa para acentos/estados puntuales.
- Revisar FAB del asistente y controles de adopción/acciones para que no se solapen ni tapen contenido.
- Revisar SafeArea, scroll, padding inferior con NavigationBar y accesibilidad (contraste, labels, tamaños táctiles).
- Mantener sin cambios autenticación, Supabase, API, economía, persistencia y navegación funcional, salvo que una corrección visual lo requiera y se documente.
- Integrar los entregables de Alex sin renombrar ni eliminar estados/frames que la animación use.

## Trabajo para Alex
- Auditar los estados y ciclos actuales de Michi, Nube y Pipo, así como la máquina/coordinador de animaciones.
- Informar qué sprites/frames y transiciones ya están completos y cuáles son limitaciones reales de assets.
- Proponer movimientos y microinteracciones que encajen con la dirección visual; no sustituir sprites ni alterar lógica de adopción/economía.
- Entregar a Félix nombres de estados, contratos/eventos, duraciones y dependencias antes de que se integren cambios de motion.
- Evitar introducir ciclos intensivos o timers innecesarios; respetar visibilidad del parque y reducir trabajo cuando la pantalla no está activa.

## Criterios de aceptación de Ana
- Verde bosque reconocible como color principal en Inicio, Animales y navegación.
- Rosa reservado para detalles, selección, celebración o acentos; no como fondo dominante de todas las pantallas.
- Tarjetas, radios, tipografía, iconografía, sombras y espacios con un lenguaje coherente.
- Mascotas mantienen su identidad y proporciones; la animación se siente intencional y no desplaza controles.
- Sin solapamientos, contenido cortado ni controles ocultos por FAB o barra inferior.
- No se pierden fondos, sprites, pantallas ni funciones existentes.

## Validación obligatoria de Félix
- Ejecutar `flutter analyze` y `flutter test`.
- Compilar APK debug.
- Revisar capturas nuevas de Inicio, Animales y Perfil en la misma resolución/dispositivo.
- Informar resultados reales y separar errores previos de errores introducidos.
- No declarar una prueba visual Android si no se ejecutó en emulador o dispositivo.

## Orden de trabajo
1. Alex documenta el contrato actual de animaciones y posibles cambios.
2. Ana valida dirección visual y prioridades.
3. Félix implementa la normalización visual y la integración acordada.
4. Alex valida que el motion siga funcionando.
5. Ana revisa capturas finales y devuelve ajustes visuales.
6. Félix ejecuta validación técnica y entrega resumen.
