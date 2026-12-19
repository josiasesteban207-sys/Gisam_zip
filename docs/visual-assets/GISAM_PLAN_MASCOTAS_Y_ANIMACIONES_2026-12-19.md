# GISAM | Plan de trabajo de mascotas y animaciones
**Fecha:** 19-12-2026  
**Rama de referencia:** `ana/gratitude-garden-redesign`  
**Coordinación:** Ana (arte y recursos), Alex (motion), Félix (integración Flutter)

## 1. Fuentes visuales confirmadas

El catálogo `docs/visual-assets/README.md` indica que los recursos se procesaron desde estos ZIP de WhatsApp:

- `WhatsApp Unknown 2026-12-18 at 11.17.30 PM.zip`
- `WhatsApp Unknown 2026-12-18 at 11.17.37 PM.zip`

El paquete consolidado se identifica como `GISAM_recursos_visuales_oficiales.zip`. La documentación enumera diez recursos:

| Ruta | Contenido |
|---|---|
| `wellbeing/semaforo_emocional.jpg` | Semáforo emocional |
| `wellbeing/catalogo_emociones.jpg` | Catálogo de emociones |
| `pets/mascotas_animaciones_a.webp` | Hoja de sprites y secuencias |
| `pets/mascotas_animaciones_b.webp` | Secuencias adicionales |
| `pets/mascotas_retrato.webp` | Retratos y poses |
| `pets/mascotas_expresiones.webp` | Expresiones |
| `pets/mascotas_iconos.webp` | Iconos |
| `pets/mascotas_vestuario.webp` | Accesorios y vestuario |
| `bonsai/bonsai_etapas.webp` | Cuatro etapas del bonsái |
| `bonsai/bonsai_animaciones.webp` | Variaciones y frames del bonsái |

**Estado:** el README documenta el paquete, pero también advierte que los recursos aún no están incorporados ni referenciados desde Flutter. La existencia de la documentación no demuestra que los archivos individuales estén versionados en esta rama.

## 2. Alcance de Ana: arte de mascotas

Trabajar con los cinco personajes que aparecen en el catálogo oficial: dragón, serpiente, gato, perro y pingüino.

Entregables:
- Revisar retratos, siluetas, paleta, proporciones y legibilidad en tamaño pequeño.
- Comparar cada personaje con sus frames para evitar diferencias de diseño entre poses.
- Identificar qué expresiones y acciones están realmente dibujadas.
- Preparar/organizar archivos individuales sin estirar, recolorear ni redibujar los sprites originales sin aprobación.
- Documentar rutas, dimensiones, transparencia y correspondencia entre personaje, acción y frame.
- Mantener el semáforo emocional y el catálogo de emociones como recursos de bienestar separados de la biblioteca de mascotas.

**Decisión pendiente de nomenclatura:** el código anterior usa el nombre Sakura para la serpiente, mientras que notas posteriores mencionan Sibil. No renombrar en código ni en assets hasta confirmar con el catálogo visual cuál es el nombre oficial.

## 3. Alcance de Alex: animación

- Inspeccionar las hojas WebP y medir los límites reales de cada frame antes de definir recortes.
- Crear un mapa de secuencias por personaje y acción.
- Implementar solo acciones respaldadas por frames válidos: reposo, caminar, comer, baño, dormir, jugar y movimientos/expresiones adicionales si están presentes.
- Pulir respiración, parpadeo y transiciones sin alterar el arte.
- Respetar movimiento reducido, visibilidad de pantalla y ciclo de vida; detener controladores cuando no correspondan.
- Verificar escalado, fluidez y carga de assets en Android y Flutter Web.

No asumir una cuadrícula uniforme ni inventar frames que no estén en las hojas.

## 4. Alcance de Félix: integración

- Incorporar assets bajo `mobile/assets/themes/pets/mascotas/` solo después de confirmar rutas y nombres.
- Actualizar declaración de assets en `pubspec.yaml`.
- Integrar las secuencias en `GisamPetOption` y `GisamPetSprite` sin afectar adopción, cuidados, economía, XP ni backend.
- Añadir pruebas para selección de secuencias, cambio de acción y ausencia de archivos.
- Ejecutar y registrar `flutter analyze`, `flutter test` y builds pertinentes.

## 5. Criterios de aceptación

1. Cada asset referenciado existe y se puede cargar.
2. Las cinco mascotas mantienen identidad visual coherente entre retrato y animación.
3. No aparecen frames vacíos, recortes incorrectos ni saltos de posición.
4. Android y Flutter Web muestran las mascotas correctamente.
5. Movimiento reducido y ciclo de vida se respetan.
6. Las pruebas incluyen resultados reales y reproducibles.
7. El trabajo se entrega mediante rama y PR; no se modifica `main` directamente.

## 6. Estado al crear este plan

- Documentación de recursos revisada.
- Dos issues de coordinación actualizados: #2 (Ana) y #3 (Alex).
- No se declara que Ana o Alex hayan completado tareas ni que las animaciones estén integradas.
- No se declaran pruebas de Android/Web ejecutadas.
- Siguiente bloqueo técnico: comprobar que el ZIP consolidado y los WebP individuales estén accesibles para inspección e integración.
