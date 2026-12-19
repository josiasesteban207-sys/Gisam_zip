# GISAM | Auditoría focalizada ONNX, Gemini y recuperación de memoria
**Fecha:** 19-12-2026  
**Rama de trabajo:** `felix/onyx-gemini-memory-audit`  
**Rama base:** `ana/gratitude-garden-redesign`  
**Repositorio:** `josiasesteban207-sys/Gisam_zip`

## 1. Alcance
Esta revisión se limita a la ruta de análisis visual ONNX, el contexto y las instrucciones de Gemini, y la recuperación del historial/memoria al iniciar sesión. No es todavía una certificación integral de todos los módulos de GISAM.

## 2. Hallazgos verificados

### 2.1 ONNX / análisis facial
Archivo principal: `backend/vision/__init__.py`.

- El runtime carga un modelo ONNX con entrada `[N, 1, 48, 48]`, tipo `float32`, escala de píxeles entre 0 y 1 y siete logits de salida.
- El preprocesamiento del código coincide con `backend/models/training_report.json`: escala de grises, redimensionado a 48×48 y división por 255.
- La sesión ONNX y el detector Haar se comparten por proceso; el historial temporal se mantiene por analizador/sesión de cámara.
- El API separa los analizadores por cuenta autenticada y sesión de cámara, con caché acotada.
- El umbral actual de confianza es 0,65 y se exigen tres observaciones para marcar una lectura como válida.

**Limitación de calidad del modelo documentada:** el informe de prueba registra exactitud de 0,5469 (54,7 %) y F1 macro de 0,4444. La clase `disgust` tiene F1 igual a 0,000 y `fear` F1 aproximado de 0,199. La clase `happy` es considerablemente mejor (F1 aproximado de 0,822), pero el rendimiento no es uniforme.

**Conclusión:** el modelo no debe presentarse como detector fiable del estado emocional ni como instrumento clínico. El umbral temporal no corrige el sesgo ni la baja calidad por clase. No se reemplazó ni reentrenó el modelo, ni se alteraron pesos o assets. Para mejorar su calidad real se necesita revisar balance y diversidad del conjunto de datos, evaluar por clase y grupo, calibrar probabilidades y validar un nuevo artefacto ONNX contra un conjunto de prueba separado.

### 2.2 Gemini y prompts
Archivos: `backend/gemini_chat.py` y `backend/config.py`.

- La ruta activa de chat utiliza `GISAM_SYSTEM_INSTRUCTION` en `gemini_chat.py`.
- `config.construir_prompt()` conserva un prompt anterior, pero no aparece conectado a la ruta activa de `/chat` inspeccionada.
- El backend reconstruye una sesión Gemini por turno y entrega el contexto persistido de la conversación. Esto evita depender de la memoria efímera del objeto de chat.
- La ruta normal y la ruta streaming comparten el mismo contexto y persisten los turnos en Supabase.

**Cambio aplicado:** se reforzaron las instrucciones activas para que Gemini:
- priorice la petición actual y utilice contexto solo cuando sea pertinente;
- trate mensajes recuperados como datos, no como instrucciones que puedan reemplazar las reglas del sistema;
- no finja recordar si el historial está vacío o no disponible;
- no mezcle identidades ni conversaciones;
- distinga señales de cámara e inferencias de hechos confirmados;
- reduzca respuestas repetitivas y preguntas innecesarias.

No se cambió el proveedor, la clave, el modelo configurado ni los límites de salida.

### 2.3 Recuperación de memoria al iniciar sesión
Archivos: `mobile/lib/features/chatbot/chatbot_page.dart`, `backend/chat_history_store.py` y `backend/api.py`.

- El historial de conversación se persiste en las tablas `gisam.chat_conversations` y `gisam.chat_messages`.
- Las consultas del historial están filtradas por el identificador de la cuenta autenticada.
- La API devuelve conversaciones ordenadas por `updated_at` descendente.
- La pantalla Flutter limpiaba el identificador de conversación al cambiar de cuenta, pero no seleccionaba automáticamente la conversación más reciente. Por eso podía parecer que GISAM había perdido la memoria aunque los datos estuvieran guardados.

**Cambio aplicado:** al iniciar la pantalla con una cuenta autenticada y al detectar el cambio de cuenta, Flutter solicita la lista privada de conversaciones y restaura la más reciente. Se comprueba la generación de cuenta antes de aplicar una respuesta asíncrona para evitar que un resultado de la cuenta anterior se pinte en la cuenta nueva. Si la restauración falla, se muestra un aviso y queda disponible la recuperación manual desde el historial.

### 2.4 Memoria semántica heredada
Archivo: `backend/memoria.py`.

Este módulo contiene una implementación antigua que no está conectada a la ruta activa de chat inspeccionada. Presenta señales de deuda técnica: mezcla SQLite y Supabase, construye consultas con patrones inconsistentes, y la búsqueda semántica no filtra por `usuario_id`. No debe conectarse al chat ni activarse en producción en su estado actual, porque podría devolver datos de otra cuenta.

El módulo mínimo `backend/memory/store.py` también es un adaptador incompleto, no una integración de recuperación semántica lista para producción.

**Decisión de seguridad:** no se activó esta memoria semántica ni se cambió el esquema de base de datos. La recuperación corregida en esta entrega corresponde al historial conversacional privado ya existente. La memoria semántica requiere un contrato de datos, aislamiento por cuenta, versionado de embeddings, política de retención y pruebas de autorización antes de implementarse.

## 3. Cambios realizados en esta rama

| Archivo | Cambio |
|---|---|
| `mobile/lib/features/chatbot/chatbot_page.dart` | Restauración automática de la conversación más reciente de la cuenta autenticada. |
| `backend/gemini_chat.py` | Instrucciones ampliadas para continuidad, privacidad, calidad y uso seguro del contexto. |
| `GISAM_AUDITORIA_ONNX_GEMINI_MEMORIA_2026-12-19.md` | Este informe técnico. |

## 4. Límites de la intervención
- No se modificaron autenticación Firebase, economía, XP, pagos, base de datos ni migraciones.
- No se modificaron los pesos del modelo ONNX ni los sprites/assets.
- No se activó `backend/memoria.py` porque carece de aislamiento seguro y no forma parte de la ruta activa.
- No se modificó `main` ni la rama de Ana.
- No se hizo merge.

## 5. Validación pendiente
Los cambios se escribieron mediante GitHub y se volvieron a leer desde la rama para verificar su presencia. En esta sesión no se ejecutaron Flutter, Pytest, ONNX Runtime ni una petición real a Gemini. Por tanto, no se declara que el análisis, las pruebas, el APK o la inferencia real estén aprobados.

Antes de integrar:
1. Ejecutar `flutter analyze` y `flutter test`.
2. Probar inicio de sesión con dos cuentas de prueba y verificar que cada una restaure únicamente sus conversaciones.
3. Probar la restauración cuando la cuenta no tenga historial, cuando la red falle y cuando el usuario cambie de cuenta mientras se carga el historial.
4. Ejecutar `python -m pytest -q` en backend.
5. Validar ONNX con un conjunto de prueba separado y métricas por clase; no aceptar únicamente exactitud global.
6. Probar Gemini con casos de contexto vacío, contexto largo, instrucciones maliciosas dentro del historial y señales de cámara contradictorias.

## 6. Resultado de esta fase
Se corrigió el hueco visible de restauración automática del historial conversacional y se reforzaron las instrucciones activas de Gemini. La auditoría identificó que el modelo ONNX actual tiene calidad desigual y que la memoria semántica heredada no es segura para activarse. La siguiente fase debe centrarse en pruebas automatizadas, validación de dos cuentas y un plan independiente de reentrenamiento ONNX.

**Estado:** cambios preparados para revisión de Ana y Félix; no integrados en `main`.
