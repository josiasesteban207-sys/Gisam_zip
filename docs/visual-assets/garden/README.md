# Nuevo recurso de jardín y bienestar

**Origen:** recurso adicional incorporado por Josias el 19-12-2026.  
**Archivo recibido:** `347932.jpg` (la extensión del adjunto no coincide con su contenido).  
**Formato real:** WebP  
**Dimensiones:** 1536 × 864 px  
**Tamaño:** 46,468 bytes (45.4 KiB)  
**Modo:** RGB, sin canal alfa.

## Inventario visual

- Alimentos/recursos: manzana, carbón, pastel, pollo, zanahoria y hierba.
- Objetos: burbuja, pociones roja/azul/verde/morada, moneda y ratón.
- Huevos: cinco variantes.
- Árbol: cuatro etapas de crecimiento.
- Interfaz: tres paneles de madera.
- Bienestar: cinco expresiones emocionales.

## Evaluación de Alex

El estilo pixel-art es coherente con el jardín ilustrado de GISAM y visualmente resulta más uniforme que mezclar iconos de estilos distintos. Se recomienda conservarlo como candidato oficial para los elementos que representa.

## Estado de integración

**Referencia visual registrada; pendiente de integrar en Flutter.**

El WebP recibido no tiene canal alfa y el fondo negro forma parte de la imagen. No debe incorporarse directamente al bundle de producción ni recortarse con eliminación automática del negro: el carbón, contornos y sombras contienen píxeles oscuros que podrían dañarse.

Antes de la integración:
1. Conseguir la hoja fuente con transparencia (PNG o WebP lossless con alfa), o confirmar que el fondo negro debe permanecer.
2. Obtener los límites exactos de cada sprite.
3. Confirmar qué elementos sustituyen recursos actuales y cuáles son nuevos.
4. Verificar las referencias Flutter antes de retirar recursos antiguos.

Este recurso no sustituye las hojas de animación de mascotas ni las ilustraciones oficiales del bonsái.
