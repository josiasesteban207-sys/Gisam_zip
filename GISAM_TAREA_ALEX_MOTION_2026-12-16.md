# GISAM | Encargo para Alex: Motion y animación
Fecha: 16-12-2026
Responsable: Alex
Coordinación visual: Ana
Integración: Félix

## Objetivo
Dar vida a GISAM con movimiento suave, útil y accesible. La animación debe acompañar la experiencia de bienestar, no convertirla en un videojuego ni distraer de las tareas principales.

## Identidad visual vigente
- Verde bosque: #315C46
- Verde profundo: #244635
- Salvia: #8BA88E
- Crema: #FFF8F2 y #FFFCF8
- Rosa suave: #E9A9B7
- Rosa de acento: #D9799D

## Alcance de Alex
1. Revisar y documentar los controladores y ciclos de animación existentes antes de modificarlos.
2. Bonsái: mantener las cuatro etapas (Semilla, Brote, Bonsái joven y Bonsái florecido); crear transiciones de crecimiento orgánicas y breves entre etapas. No cambiar el cálculo de nivel/XP ni la lógica de cuidados.
3. Mascotas: pulir idle, parpadeo, respiración y reacción al tocar/alimentar si esos estados ya están soportados. No redibujar ni reemplazar sprites.
4. Navegación: proponer transiciones discretas entre Inicio, Animales, Actividades y Perfil. Respetar el estado de IndexedStack y no reiniciar pantallas ni datos al cambiar de pestaña.
5. Microinteracciones: feedback visual de botones, progreso, logros y acciones completadas. No añadir sonidos ni vibración sin configuración/consentimiento existente.
6. Rendimiento: preferir AnimatedSwitcher, AnimatedContainer, TweenAnimationBuilder o AnimationController con duración limitada; usar TickerProvider correcto y liberar controladores en dispose.
7. Accesibilidad: respetar MediaQuery.disableAnimations / accesibilidad de movimiento reducido; no depender solo del movimiento para comunicar estados.
8. Responsive: comprobar 360x800, 393x852 y tablet; evitar overflow, saltos de layout y elementos que tapen FAB o navegación.

## Límites estrictos
- No cambiar paleta, tipografía, paddings, tamaños, composición ni textos: eso corresponde a Ana.
- No modificar auth, economía, Supabase, Firebase, API, modelos ni reglas de XP.
- No modificar archivos de sprites ni reemplazar assets.
- No hacer refactors funcionales ajenos al motion.
- No tocar el trabajo visual de Ana sin coordinar primero.

## Archivos candidatos (confirmar antes de editar)
- lib/features/home/spirit_tree.dart
- lib/core/gisam_pet_sprite.dart y archivos de presentación de mascotas
- lib/features/navigation/gisam_shell.dart
- pantallas que contengan microinteracciones ya existentes

## Entregables
- Rama: alex/animations (si Git está configurado; aún no asumir que existe).
- Lista de archivos modificados y motivo.
- Antes/después breve de cada animación.
- Confirmación de que sprites y lógica funcional quedaron intactos.
- Ejecutar flutter analyze y pruebas pertinentes; reportar resultado real.
- No integrar a main. Entregar cambios para revisión de Ana y Félix.

## Criterios de aceptación de Ana
- Movimiento sutil, fluido y coherente con el jardín botánico.
- Sin parpadeos bruscos, rebotes exagerados ni loops innecesarios.
- Sin desbordamientos ni pérdida de estado al navegar.
- Movimiento reducido respetado.
- flutter analyze sin nuevos errores.
