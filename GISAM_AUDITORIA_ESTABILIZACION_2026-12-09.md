# GISAM — Auditoría de estabilización

**Fecha:** 9 de diciembre de 2026  
**Proyecto:** `C:\Users\User\Documents\gisi`  
**Alcance:** auditoría y estabilización de backend, Supabase, autenticación, IA, visión y aplicación Flutter.

## 1. Resultado ejecutivo

La aplicación Flutter supera el análisis estático y sus pruebas automatizadas. El backend FastAPI está en ejecución, responde en `/health`, se conecta al esquema `gisam` de Supabase y se verificó una petición real a Gemini. El modelo ONNX carga correctamente.

Se corrigió la exposición del esquema de Supabase y se eliminó el uso de SQLite para las relaciones de amistad activas. No se eliminaron tablas ni registros antiguos.

## 2. Respaldo previo

Se creó una copia independiente antes de modificar el proyecto:

- **Ruta:** `C:\Users\User\Documents\GISAM_BACKUP_20261209_174057`
- **Contenido:** 475 archivos.
- **Tamaño copiado:** aproximadamente 63,34 MB.
- **Resultado:** copia completada sin errores.
- **Exclusiones:** cachés y carpetas de compilación.

El respaldo está en el mismo equipo. Conviene copiarlo además a un dispositivo externo o almacenamiento seguro.

## 3. Cambios aplicados

### Backend y pruebas

- Se corrigió el test de autorización administrativa para simular la consulta de cuenta y no depender de la disponibilidad de Supabase.
- Se mantuvo la comprobación real: una cuenta regular no puede ejecutar una operación administrativa y recibe HTTP 403.
- Se añadieron funciones de lectura y escritura de amistades en `services/supabase_gisam_store.py`.
- Las rutas activas de amistad en `api.py` ahora usan Supabase y mantienen la relación recíproca.
- Se añadieron tres pruebas unitarias para amistades.
- El backend se reinició con el código actualizado.

### Supabase

El proyecto contiene el esquema `gisam` y 13 tablas. El Data API no exponía el esquema, aunque existía en PostgreSQL. Se configuró PostgREST para exponer:

```text
public, graphql_public, gisam
```

Se recargaron la configuración y la caché de esquema. Después se verificó una consulta real a `gisam.accounts`.

La clave utilizada por el backend tiene formato de clave secreta de servidor (`sb_secret_...`). La búsqueda en el código móvil no encontró referencias a claves secretas ni a `SUPABASE_KEY`.

**Permisos comprobados:**
- Las tablas de `gisam` tienen RLS habilitado.
- `service_role` dispone de permisos de servidor sobre las tablas y funciones utilizadas.
- No se concedió acceso general a `anon` ni a `authenticated`.
- No se desactivó RLS.

**Importante:** la exposición se fijó mediante `ALTER ROLE authenticator SET pgrst.db_schemas`. Esta es una configuración manual de PostgREST. Si se cambia la lista de esquemas en el Dashboard, hay que comprobar que no se contradiga con esta configuración.

### Documentación y seguridad local

- Se reescribió `README.md` para reflejar Firebase Authentication, FastAPI, Supabase, Gemini y ONNX.
- Se reforzó `.gitignore` para excluir archivos `.env`, respaldos de entorno, bases SQLite, cachés y artefactos generados.
- Se comprobó que el proyecto Firebase configurado en Android coincide con el identificador utilizado por el backend.

## 4. Verificaciones realizadas

| Componente | Resultado |
|---|---|
| Python | 3.12.10 operativo |
| FastAPI | `/health` responde correctamente |
| API OpenAPI | Documento disponible; rutas de amistades presentes |
| Backend Pytest | **54 pruebas aprobadas** |
| Sintaxis Python | Compilación de módulos sin errores |
| Flutter Analyze | **Sin problemas** |
| Flutter Test | **25 pruebas aprobadas** |
| APK debug | Compilación correcta |
| Gemini | Petición real completada con `gemini-3.5-flash-lite` |
| ONNX | Modelo cargado: entrada 1×48×48, salida de 7 clases |
| ONNX Runtime | `CPUExecutionProvider` |
| Supabase | Consulta real a `gisam.accounts` correcta |
| Firebase Android | Identificador de proyecto coincidente |
| Claves secretas en código móvil | 0 coincidencias |

La suite backend emitió una advertencia deprecada de Starlette/AnyIO, pero no falló ninguna prueba.

### Estado del servicio

La última respuesta de `/health` fue:

- `ok: true`
- versión API: `0.2.3`
- Gemini configurado: `true`
- modelo: `gemini-3.5-flash-lite`
- visión: `ready`

## 5. Hallazgos de seguridad y mantenimiento

Los asesores de Supabase devolvieron 18 avisos informativos de tablas con RLS habilitado pero sin políticas. En el diseño actual, el backend usa una clave secreta de servidor y realiza la autorización por cuenta; no se concede acceso directo a los roles públicos. Por eso no se añadieron políticas abiertas para silenciar el aviso.

También aparecieron nueve índices sin uso observado. No se eliminaron: la ausencia de uso puede deberse a que el proyecto tiene poco tráfico y no demuestra que los índices sean innecesarios.

Hay tablas y esquemas antiguos en `public` y `gisi`. No se borraron.

## 6. Persistencia y límites conocidos

- Cuentas, roles, perfiles, árbol, misiones, economía, amistades y diario cifrado: Supabase.
- Las rutas activas de amistades ya no usan el almacenamiento SQLite.
- `backend/data/gisam_state.db` conserva tablas y datos de versiones anteriores; no se eliminó.
- La valoración de respuestas sigue guardándose en SQLite local.
- El historial de chat se mantiene en memoria del proceso y no sobrevive a un reinicio.
- Las pruebas de comunidad Flutter comprueban separación local por cuenta; no se ha certificado una sincronización comunitaria en Supabase.
- No se creó una cuenta de prueba real ni se completó un registro/inicio de sesión E2E con Firebase. No se modificaron cuentas reales para simular esa prueba.
- No se realizó todavía una prueba visual completa en un teléfono físico.

## 7. Advertencias de compilación Android

La compilación debug terminó correctamente, pero el APK debug pesa aproximadamente 243 MiB porque incluye runtime de depuración y varias arquitecturas. No es el artefacto recomendado para distribuir.

La primera compilación release detectó que `gisam_splash.png` contenía datos JPEG a pesar de su extensión PNG. Se convirtió el mismo recurso a PNG real, conservando su resolución de 1254×1254 y verificando su integridad. Se inició una nueva compilación release dividida por ABI; su resultado no se confirmó durante esta auditoría, por lo que no se declara un APK release terminado.

Gradle mostró una advertencia de compatibilidad futura de `mobile_scanner` con Kotlin Gradle Plugin, además de advertencias de Java/Gradle. No impidieron la compilación debug. La configuración actual de `release` usa la firma debug; ese artefacto sirve para pruebas internas, no para publicar en una tienda.

## 8. Próximas tareas

1. Completar la comprobación de registro, inicio de sesión por correo y Google con una cuenta de prueba controlada.
2. Instalar y recorrer el APK en un teléfono físico.
3. Completar el respaldo fuera del mismo PC.
4. Revisar el futuro de la persistencia de valoraciones e historial.
5. Decidir si la comunidad debe migrarse a Supabase.
6. Actualizar `mobile_scanner` cuando exista una versión compatible verificada.
7. Configurar una firma de producción antes de cualquier distribución pública.

---

**Conclusión:** GISAM queda con backend operativo, conexión a Supabase recuperada, Gemini y ONNX comprobados, suite Flutter y backend aprobadas y un APK de depuración generado. La autenticación E2E y la validación visual en dispositivo real siguen pendientes y no se presentan como verificadas.


## 9. Verificación posterior del APK Release (9 de diciembre de 2026)

La compilación `flutter build apk --release --split-per-abi` terminó con código de salida 0. Se generaron y verificaron los siguientes artefactos:

| Archivo | Tamaño | SHA-256 |
|---|---:|---|
| `app-arm64-v8a-release.apk` | 30.824.705 bytes | `693834C2858CA2E00F7CC9234052A90F80CB24D893EC636171A0C9C9ED14BA7B` |
| `app-armeabi-v7a-release.apk` | 26.678.131 bytes | `7FF90D622E7493BA985964739EC8D397E7878651BF3E90292C57F55E0DFEA625` |
| `app-x86_64-release.apk` | 33.364.220 bytes | `267467821AD2EA399ACE71B372AB1327F90FC2E1E6E6AC03B1E4025992F13884` |

- Los tres APK pasaron `zipfile.testzip()` sin errores.
- Los tres pasaron `apksigner verify`; firma APK v2 válida.
- Los tres declaran el paquete `gisam.app` y versión `0.2.0`. Los versionCode por ABI son 2001, 1001 y 4001, respectivamente.
- El identificador Android de Firebase en `google-services.json` coincide con `gisam.app`.
- El manifiesto declara INTERNET y CAMERA; la cámara está marcada como hardware no obligatorio.
- La firma continúa siendo Android Debug. No usar estos artefactos como publicación final en tienda.
- La consulta `adb devices -l` no encontró dispositivos conectados. La instalación y prueba visual en hardware quedan pendientes.


## 10. Prueba de instalación y arranque en emulador Android

- AVD disponible: `Pixel_10` (Android Emulator x86_64).
- Dispositivo ADB: `emulator-5554`; arranque completado (`sys.boot_completed=1`).
- APK instalado: `app-arm64-v8a-release.apk`; `adb install -r` devolvió `Success`.
- Paquete probado: `gisam.app`.
- Versión instalada: `0.2.0`; versionCode `2001`; minSdk `24`; targetSdk `36`.
- Actividad principal observada en primer plano: `gisam.app/.MainActivity`.
- Proceso de la aplicación activo durante la comprobación (PID reportado por Android: `5154`).
- Búsqueda de `FATAL EXCEPTION` / `Process: gisam.app` en el logcat consultado: 0 coincidencias.
- Resultado: instalación y arranque inicial del APK Release confirmados en emulador. Esto no certifica todavía flujos de autenticación, navegación completa, persistencia, cámara/QR ni comportamiento de hardware; requieren pruebas funcionales específicas y, para sensores/cámara física, dispositivo real.


## 11. Smoke test visual de navegación en Pixel_10

- Se capturaron y revisaron las pantallas Inicio, Animales, Actividades y Perfil; las cuatro pestañas responden a la navegación y renderizan contenido.
- Animales muestra el compañero Michi, indicadores de hambre/cariño y acciones de cuidado/juego. No se ejecutaron acciones que consuman monedas o alteren progreso.
- Actividades muestra Respira y florece, Respiración, Diario y Gratitud.
- Perfil muestra estado de Usuario invitado, progreso y acceso a autenticación.
- El acceso al chat abre GISAM Bienestar y muestra el requisito de iniciar sesión con Google para habilitar el chat.
- El formulario de autenticación muestra correo/contraseña, crear cuenta y continuar con Google. No se enviaron credenciales ni se creó una cuenta; el flujo real de Firebase/Google queda pendiente de E2E con cuenta de prueba autorizada.
- Tras navegar y abrir chat/autenticación, el proceso continuó activo y el recuento consultado de excepciones fatales fue 0.
- Capturas guardadas en `C:\Users\User\Documents\gisi\gisam_emulator_*.png` para referencia de la auditoría.


## 12. Pantalla de registro

- Desde Perfil se abrió la pantalla de autenticación y se accedió al formulario de registro.
- El formulario renderiza campos Nombre, Correo electrónico y Contraseña, botón Crear mi cuenta y retorno a inicio de sesión.
- No se enviaron datos ni se creó un usuario. La integración real con Firebase Auth y Google OAuth sigue sin certificación E2E.
- El proceso de GISAM permaneció activo; el recuento consultado de excepciones fatales fue 0.
- Hallazgo visual no bloqueante: el arte del splash/login muestra el texto `Semi_Gisam`, mientras la identidad principal de la app es `GISAM`. Revisar si se desea unificar el nombre antes de la entrega; no se modificó sin autorización específica.

## 10. Corrección Google Sign-In y validación Release (2026-12-10)

- Actualizada la integración Flutter `google_sign_in` a 7.2.0; resolución Android `google_sign_in_android` 7.2.20. Inicialización única en `main()` y flujo `authenticate()` con uso exclusivo del ID token para Firebase Auth.
- Se mantuvieron sin cambios `google-services.json`, el proyecto Firebase `gisam-387a9`, el package `gisam.app` y el OAuth Web Client ID configurado. El APK Release contiene los recursos Android `google_app_id`, `default_web_client_id`, `gcm_defaultSenderId`, `google_api_key` y `project_id`.
- Generados nuevamente los APK split Release el 10-12-2026 a las 21:08. Los tres conservan package `gisam.app`, versionName `0.2.0`, minSdk 24 y targetSdk 36. Verificación de firma APK v2 e integridad ZIP realizada; APK x86_64 instalado en Pixel_10 emulator con versionCode 4001.
- GISAM inició en el emulador y mostró la pantalla principal sin excepción fatal. Al pulsar “Continuar con Google” se abrió `GoogleSignInActivity` de Google Play Services y mostró el selector de cuentas. En la captura posterior al intento no aparecieron `GoogleAuthUtil`, `DEVELOPER_ERROR`, `ApiException` ni `FirebaseApp not initialized`.
- Backend FastAPI `/health` respondió `ok=true`, Gemini disponible y visión lista. OpenAPI confirma `POST /auth/firebase/session`, que valida el ID token Firebase y emite la sesión GISAM.
- Pendiente de E2E real: la selección de la cuenta debe realizarla el usuario en el selector del emulador. No se seleccionó la cuenta ni se creó/modificó una cuenta Firebase/Supabase. Por tanto, la autenticación completa hasta Supabase aún no está certificada.
- Nota de distribución: el build Release actual continúa usando firma debug; no publicarlo en tienda. La firma de producción requiere keystore definitivo y registro de su SHA-1/SHA-256 en Firebase/Google Cloud.
