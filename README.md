# GISAM

GISAM es una aplicación Flutter con un backend FastAPI. La aplicación integra autenticación Firebase, persistencia PostgreSQL en Supabase, Gemini y un modelo local ONNX para análisis visual opcional.

## Arquitectura actual

- **Aplicación móvil:** Flutter en `mobile/`.
- **Identidad:** Firebase Authentication (correo/contraseña y Google).
- **API:** FastAPI en `backend/api.py`, puerto 8000.
- **Sesión de GISAM:** el backend verifica el ID token de Firebase y emite un token de acceso propio para las rutas protegidas.
- **Base de datos canónica:** Supabase PostgreSQL, esquema `gisam`.
- **IA conversacional:** Gemini, con sesiones separadas por cuenta.
- **Visión:** ONNX Runtime local, actualmente con `CPUExecutionProvider`.
- **Diario:** cifrado de extremo a extremo en el cliente; Supabase almacena únicamente el texto cifrado y el material de clave envuelto.

### Responsabilidades de almacenamiento

| Datos | Almacenamiento |
|---|---|
| Cuentas GISAM, roles e identidad Firebase vinculada | Supabase `gisam.accounts` |
| Perfiles, árbol y misiones | Supabase `gisam` |
| Economía, monedas y compras | Supabase `gisam` |
| Amistades | Supabase `gisam.friendships` |
| Diario cifrado | Supabase `gisam.diary_entries` y `gisam.diary_keyrings` |
| Valoraciones de respuestas | SQLite local, compatibilidad heredada |
| Historial de chat | Memoria del proceso; no es persistencia permanente |
| Tablas de progreso antiguas | SQLite local, legado; las rutas activas de progreso usan Supabase |

El archivo `backend/data/gisam_state.db` conserva datos de versiones anteriores. No eliminarlo sin una migración y una verificación de que no quedan consumidores activos.

## Requisitos

- Flutter instalado y disponible en `PATH`.
- Python 3.12 recomendado para el entorno auditado.
- Acceso al proyecto Supabase de GISAM.
- Proyecto Firebase configurado para Android.
- Clave válida de Gemini para las funciones de IA.

## Variables del backend

Configura `backend/.env` localmente. Nunca publiques este archivo ni compartas sus valores.

- `SUPABASE_URL`: URL base del proyecto Supabase.
- `SUPABASE_KEY`: clave secreta de servidor (formato `sb_secret_...`). Nunca debe incluirse en Flutter ni en recursos públicos.
- `GISAM_JWT_SECRET`: secreto aleatorio robusto para firmar las sesiones de la API.
- `GEMINI_API_KEY`: clave de Gemini.
- `GEMINI_MODEL`: modelo configurado; actualmente se ha verificado `gemini-3.5-flash-lite`.
- `FIREBASE_PROJECT_ID`: identificador Firebase; el código usa `gisam-387a9` como valor predeterminado.
- `FACE_EMOTION_MODEL_PATH`: ruta opcional del modelo ONNX.

No copies claves de ejemplo ni secretos dentro del código fuente.

## Supabase y seguridad

El backend accede a Supabase con una clave secreta de servidor. La aplicación móvil no debe recibir esa clave ni conectarse con ella directamente.

El esquema `gisam` debe permanecer incluido en los esquemas expuestos por el Data API. En el proyecto auditado se configuró PostgREST con:

```text
public, graphql_public, gisam
```

Esta configuración se estableció en el rol `authenticator` mediante la configuración de PostgREST. Si se modifica la lista de esquemas expuestos desde el Dashboard, comprueba que no exista una configuración manual que la sobrescriba.

Las tablas de GISAM tienen RLS habilitado. El acceso de la aplicación se realiza a través del backend de confianza; no se concedió acceso directo general a `anon` ni a `authenticated`. El backend valida la identidad, el propietario de cada recurso y los permisos administrativos antes de operar con la clave de servidor.

No desactives RLS ni añadas políticas generales para ocultar errores de permisos.

## Instalar dependencias

Desde PowerShell, en la raíz del proyecto:

```powershell
cd backend
python -m pip install -r requirements.txt
```

Después:

```powershell
cd ..\mobile
flutter pub get
```

## Iniciar el backend

Desde la raíz del proyecto:

```powershell
cd backend
python -m uvicorn api:app --host 0.0.0.0 --port 8000
```

Comprobar disponibilidad:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/health
```

La respuesta incluye la versión de GISAM, el modelo LLM configurado y el estado de inicialización de visión. La disponibilidad de una clave no sustituye una petición real de prueba a Gemini.

## Iniciar Flutter

En otra terminal:

```powershell
cd mobile
flutter run --dart-define=GISAM_API_URL=http://10.0.2.2:8000
```

En el emulador Android, `10.0.2.2` apunta al equipo anfitrión.

En un teléfono físico, utiliza la IPv4 del PC y permite el puerto 8000 únicamente en la red privada de desarrollo:

```powershell
flutter run --dart-define=GISAM_API_URL=http://192.168.1.10:8000
```

Sustituye la dirección de ejemplo por la IPv4 real del PC.

También se puede utilizar ADB:

```powershell
adb devices
adb -s <serial-del-telefono> reverse tcp:8000 tcp:8000
flutter run -d <serial-del-telefono> --dart-define=GISAM_API_URL=http://127.0.0.1:8000
```

## Lanzador de desarrollo

Desde la raíz, ejecuta:

```powershell
.\Corrido.bat
```

El lanzador inicia el emulador `Pixel_10`, selecciona automáticamente un puerto TCP libre entre 8000 y 8999 mediante `backend/select_port.ps1`, inicia FastAPI con `GISAM_PORT`, espera la comprobación de `/health` en ese puerto e inyecta la URL correcta en Flutter mediante `--dart-define=GISAM_API_URL`. Así no depende del puerto 8000 ni se conecta por accidente a una instancia antigua que siga ejecutándose.

Para desarrollo manual, conserva el mismo puerto en los dos procesos: configura `GISAM_PORT` al iniciar FastAPI y usa la misma dirección en `GISAM_API_URL` al iniciar Flutter. El valor predeterminado 8000 de la app solo se utiliza cuando no se proporciona `GISAM_API_URL`.

## Firebase Admin y eliminación de cuentas

Para que el panel administrador pueda eliminar también la identidad de Firebase
Authentication, configura la credencial privada únicamente en el backend.
Sigue los pasos de [backend/FIREBASE_ADMIN_SETUP.md](backend/FIREBASE_ADMIN_SETUP.md).
Sin esa credencial, el backend rechazará la eliminación de una cuenta vinculada
con un error explícito, sin fingir que fue eliminada.

Los QR de amistad duran cinco minutos y están firmados por HMAC. Se vinculan al
ID interno de la cuenta GISAM y a una huella SHA-256 del UID de Firebase Auth
registrado en `accounts.firebase_uid`. Al escanear, el backend comprueba que
la identidad Firebase siga siendo la misma. No se coloca el UID en claro dentro
del QR ni se usa el correo como identificador.

## Pruebas y compilación

Backend:

```powershell
cd backend
python -m pytest -q
```

Flutter:

```powershell
cd mobile
flutter analyze
flutter test
```

APK de depuración:

```powershell
flutter build apk --debug
```

El APK se genera en `mobile/build/app/outputs/flutter-apk/app-debug.apk`.

## Componentes heredados

- `backend/server.py` es un servidor Flask antiguo en el puerto 5000. No es el backend que utiliza la aplicación móvil actual.
- `backend/services/user_state.py` conserva operaciones SQLite antiguas. Las rutas activas de amistades ya utilizan Supabase.
- `backend/services/api_progress.py` permanece para guardar valoraciones de respuestas sin almacenar el contenido del chat.
- `backend/data/gisam_state.db` conserva tablas antiguas. No borrar ni migrar sin verificar primero los datos.

## Estado de la auditoría

Consulta `GISAM_AUDITORIA_ESTABILIZACION_2026-12-09.md` para el registro de comprobaciones, cambios, advertencias y pruebas de esta estabilización.

Antes de publicar la aplicación, utiliza HTTPS, revisa los orígenes CORS, las reglas de Firebase, los permisos Android, las políticas de privacidad y el proceso de firma de producción.
