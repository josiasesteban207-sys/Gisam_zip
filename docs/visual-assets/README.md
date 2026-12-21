# Recursos visuales oficiales de GISAM

Paquete preparado desde los dos ZIP de WhatsApp entregados el 18-12-2026.

## Estado
- 10 recursos procesados y organizados localmente.
- El renderer Flutter ya está conectado a la hoja `mascotas_animaciones_b.webp` con atlas de 12 columnas x 5 filas.
- Las dos infografías se conservan como JPEG.
- Las ocho hojas de sprites se convierten a WebP con transparencia en el fondo negro casi puro (umbral RGB < 12), conservando las dimensiones.
- El paquete ZIP completo se adjunta en la conversación como `GISAM_recursos_visuales_oficiales.zip`.

## Archivos del paquete

| Ruta | Contenido |
|---|---|
| `wellbeing/semaforo_emocional.jpg` | Infografía del semáforo emocional |
| `wellbeing/catalogo_emociones.jpg` | Catálogo de emociones |
| `pets/mascotas_animaciones_a.webp` | Hoja de sprites de animales con secuencias |
| `pets/mascotas_vestuario.webp` | Accesorios y vestuario |
| `pets/mascotas_retrato.webp` | Retratos/poses de dragón, serpiente, gato, perro y pingüino |
| `pets/mascotas_expresiones.webp` | Expresiones faciales |
| `pets/mascotas_animaciones_b.webp` | Secuencias adicionales de movimiento |
| `pets/mascotas_iconos.webp` | Iconos individuales de mascotas |
| `bonsai/bonsai_etapas.webp` | Cuatro etapas de crecimiento del bonsái |
| `bonsai/bonsai_animaciones.webp` | Variaciones/frames del bonsái |

## Integración Flutter de mascotas

Los dos spritesheets deben copiarse a estas rutas del proyecto Flutter:

- `mobile/assets/themes/pets/mascotas_animaciones_a.webp`
- `mobile/assets/themes/pets/mascotas_animaciones_b.webp`

`mobile/pubspec.yaml` ya registra ambas rutas. `mobile/lib/core/gisam_pet_sheet_sprite.dart` recorta y anima cuatro frames por acción desde la hoja B. El orden de filas esperado es: dragón, serpiente, gato, perro y pingüino. Las acciones usan los grupos de frames 0-3 (reposo), 4-7 (caminar) y 8-11 (acciones). `GisamPetSprite` delega a este renderer para esas mascotas y conserva el renderer vectorial para Nube.

**Pendiente de publicación:** los binarios WebP todavía no están en el repositorio, por lo que el build Flutter no quedará completo hasta copiar esos dos archivos a las rutas anteriores. No se han ejecutado `flutter pub get`, `flutter analyze` ni pruebas en esta sesión.

## Guía para Alex
1. Concentrarse en motion: respiración, parpadeo, reacciones y transiciones suaves.
2. Mantener consistentes las proporciones, anclajes y siluetas de cada mascota.
3. Usar las hojas como fuente de frames, no redibujar ni reemplazar los sprites.
4. Respetar las cuatro etapas del bonsái y sincronizar transiciones sin cambiar la lógica de XP.
5. No modificar autenticación, economía, base de datos ni API.
6. Revisar el ZIP y confirmar los límites de cada frame antes de implementar el recorte/sprite animation.

## Nota de integración
El código ya referencia los spritesheets y el `pubspec.yaml` registra sus rutas. Falta publicar/copiar los dos binarios WebP al árbol de Flutter. Esta documentación no implica que se hayan ejecutado pruebas Flutter.
