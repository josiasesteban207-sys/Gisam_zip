# GISAM — Fase 2: integración real y certificación

**Fecha:** 17 de diciembre de 2026  
**Alcance:** Firebase Authentication/Admin, Google OAuth, Supabase, Gemini y validación incremental.  
**Entorno:** proyecto Android/Firebase `gisam-387a9`; backend local conectado al Supabase configurado en `backend/.env`.

## Resultado

La llamada real de Gemini y la conexión de lectura a Supabase se verificaron. Se encontró y corrigió la selección del cliente OAuth en Android: Flutter fijaba un ID de cliente distinto al generado por `google-services.json`; ahora Android deja que `google_sign_in_android` lea `default_web_client_id` del recurso Firebase generado. El APK debug volvió a compilar.

La certificación E2E de cuentas y Google sigue pendiente. No se creó ni modificó una cuenta real: esta máquina no tiene una credencial de Firebase Admin, y aún falta la cuenta de prueba/mailbox que la persona responsable confirmó que preparará.

## Evidencias

| Verificación | Resultado y evidencia |
|---|---|
| Gemini real | `GisamChat` llamó al modelo configurado `gemini-3.5-flash-lite`; se recibió respuesta y el marcador sintético `GISAM_GEMINI_OK`. No se pasó por el endpoint que persiste conversaciones. |
| Supabase real | Consulta de solo lectura a `gisam.accounts` ejecutada correctamente; el conteo observado fue 3. No se devolvieron valores de perfil ni se escribieron registros. |
| Esquema de vínculo | `gisam.accounts` acepta la selección de `id,firebase_uid` (consulta con límite 0); la columna `firebase_uid` está disponible. |
| API | FastAPI arrancó; `/health` devolvió `ok=true`, GISAM `0.2.3`, visión `ready`; OpenAPI enumeró 31 rutas. El endpoint de perfil sin sesión respondió 401. |
| Google Android, archivos | Proyecto Firebase y paquete `gisam.app` coinciden. Existe un cliente OAuth Android con huella SHA-1, y esta coincide con la llave debug local. El cliente web generado desde `google-services.json` no era el ID fijado en Flutter; la app ya usa el recurso generado como origen de verdad en Android. |
| APK después del ajuste OAuth | `flutter build apk --debug` finalizó correctamente. Gradle advirtió sobre acceso nativo Java y compatibilidad futura del plugin Kotlin; no bloquearon el build. |
| Pruebas locales ya ejecutadas en la fase previa | No se repitieron: `flutter analyze` sin problemas; 32 pruebas Flutter aprobadas; 60 pruebas backend aprobadas. La suite incluye pruebas simuladas de vinculación Firebase con contraseña heredada preservando el ID GISAM y vinculación Google por subject estable. |

## Cambios de esta certificación

- `mobile/lib/core/services/gisam_account_service.dart`: en Android `serverClientId` queda sin override para que el plugin lea el cliente web generado por Firebase. El ID público almacenado no se alteró.
- Se conserva la reparación previa que impide borrar identidades Firebase ante conflictos de sincronización.
- La recuperación de contraseña Firebase está disponible en la pantalla de acceso; requiere validar el correo con una cuenta de prueba.

## Bloqueos y pasos pendientes

1. **Firebase Admin:** no hay `FIREBASE_SERVICE_ACCOUNT_PATH`, `FIREBASE_SERVICE_ACCOUNT_JSON` ni ADC. `firebase_admin.auth.list_users` falló con `DefaultCredentialsError`. Guardar la clave de cuenta de servicio fuera del repositorio y configurar `FIREBASE_SERVICE_ACCOUNT_PATH` en `backend/.env`; no pegar el JSON en chat ni en Git. Reiniciar el backend y verificar `list_users(max_results=1)` sin imprimir usuarios.
2. **Cuenta de prueba:** provisionar un usuario dedicado de Firebase Authentication con acceso a su buzón. Iniciar sesión manualmente en el emulador o dispositivo para validar registro/login, logout, restauración y recuperación. No usar una cuenta personal de producción.
3. **Google OAuth E2E:** después de configurar una cuenta Google de prueba en el emulador/dispositivo, seleccionar esa cuenta en el selector y confirmar el canje Firebase → sesión GISAM → perfil Supabase. La configuración de proyecto/paquete/huella se verificó estáticamente, pero no se seleccionó una cuenta ni se obtuvo un token en esta fase.
4. **Migración heredada real:** la suite demuestra el enlace contra Supabase simulado y preservación del ID anterior; falta validarlo con una cuenta heredada dedicada en un entorno de prueba. No se debe asociar un perfil de producción por coincidencia de correo ni limpiar datos para preparar la prueba.
5. **Funciones principales:** esta fase no repitió navegación/funciones ya revisadas ni recorrió el APK en hardware. La compilación no equivale a certificación funcional.

## Integridad y Git

No se modificaron tablas, perfiles, identidades ni secretos. Las solicitudes Gemini y Supabase anteriores fueron sintéticas o de lectura. El commit de esta fase debe incluir solo el servicio de cuenta, la pantalla de acceso y este informe; deben quedar fuera las eliminaciones de evidencias y los cambios de interfaz preexistentes.
