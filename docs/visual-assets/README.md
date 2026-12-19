# Recursos visuales oficiales de GISAM

Paquete preparado desde los dos ZIP de WhatsApp entregados el 18-12-2026.

## Estado
- 10 recursos procesados y organizados.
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

## Guía para Alex
1. Concentrarse en motion: respiración, parpadeo, reacciones y transiciones suaves.
2. Mantener consistentes las proporciones, anclajes y siluetas de cada mascota.
3. Usar las hojas como fuente de frames, no redibujar ni reemplazar los sprites.
4. Respetar las cuatro etapas del bonsái y sincronizar transiciones sin cambiar la lógica de XP.
5. No modificar autenticación, economía, base de datos ni API.
6. Revisar el ZIP y confirmar los límites de cada frame antes de implementar el recorte/sprite animation.

## Nota de integración
Los recursos están empaquetados y listos para incorporar. No se han añadido aún al árbol de archivos de Flutter ni se han referenciado desde widgets. Esta documentación tampoco implica que se hayan ejecutado pruebas Flutter.
