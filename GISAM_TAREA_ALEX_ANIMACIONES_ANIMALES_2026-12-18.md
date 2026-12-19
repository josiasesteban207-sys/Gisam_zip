# GISAM | Encargo para Alex: animaciones de animales
Fecha: 18-12-2026
Responsable: Alex
Dirección visual: Ana
Integración Flutter: Félix

## Objetivo
Concentrar este ciclo exclusivamente en el movimiento de los compañeros animales de GISAM. Ana está preparando la presentación visual y la integración de recursos; Alex debe trabajar los ciclos y reacciones de animación, no rediseñar la pantalla.

## Animales actuales en la rama
- Michi (gato): sprites raster existentes con secuencias idle, caminata, comer y baño.
- Nube (conejo), Pipo (ave), Kairo (perro), Drakion (dragón) y Sibil (serpiente): compañeros vectoriales definidos en GisamPetSprite.
- La máquina de estados y el componente de sprite ya existen en mobile/lib/core/gisam_pet_sprite.dart y mobile/lib/core/services/gisam_economy.dart.

## Alcance de Alex
1. Auditar primero GisamPetSprite, GisamPetStateMachine y las secuencias actuales. No reemplazar ni redibujar los sprites.
2. Pulir los ciclos idle: respiración sutil, parpadeo natural y pequeñas variaciones no repetitivas.
3. Revisar caminata y transiciones de entrada/salida para evitar saltos de posición o cortes bruscos.
4. Afinar reacciones de tocar, jugar, alimentar y asear únicamente cuando el estado y los fotogramas ya estén soportados.
5. Comprobar que cada animal vuelva a idle al terminar su acción y que las acciones del usuario tengan prioridad sobre el paseo espontáneo.
6. No inventar fotogramas para acciones sin recursos. Documentar las animaciones que todavía no tienen secuencia.
7. Respetar MediaQuery.disableAnimations, TickerMode y ciclo de vida de la app. Liberar timers y AnimationController.
8. Evitar loops activos cuando la mascota no está visible.

## Límites
- No cambiar composición, paleta, tipografía, paddings, tamaños, textos ni tarjetas de la pantalla Mascotas. Eso corresponde a Ana.
- No cambiar precios, adopción, cuidados, monedas, XP, Supabase, Firebase, API ni persistencia.
- No tocar assets ni renombrar archivos.
- No modificar el bonsái ni navegación en esta tarea.
- Trabajar en una rama propia y no integrar a main.

## Entregables
- Lista de archivos modificados y motivo.
- Resumen breve del comportamiento antes/después por animal.
- Lista explícita de acciones que siguen sin animación por falta de fotogramas.
- Ejecutar flutter analyze y pruebas pertinentes, reportando el resultado real.
- Confirmar que no cambió la lógica de adopción, economía ni persistencia.

## Criterios de aceptación de Ana
- Movimiento sutil, legible y coherente con el jardín de GISAM.
- Sin rebotes exagerados ni movimientos constantes que distraigan.
- Sin pérdida de estado al cambiar de pestaña.
- Movimiento reducido y ahorro de recursos respetados.
- Sin nuevos errores de análisis.
