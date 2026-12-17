# GISAM App

Aplicación móvil Flutter de GISAM.

## Funciones

- Inicio con árbol, progreso, misiones y mascota activa.
- Registro e inicio de sesión con correo y contraseña o con Google.
- Cuentas guardadas en SQLite del backend; contraseñas protegidas con scrypt.
- Sesión móvil almacenada en el almacenamiento seguro del dispositivo.
- Fondos desbloqueables y mascotas; las monedas se obtienen jugando.
- Mascotas animadas: Michi es gratis y Luna (búho) cuesta 50 monedas.
- Catálogo personal de playlists de Spotify. La reproducción se abre en Spotify.
- Amigos, comunidad, chatbot, ajustes y modo oscuro.

## Cuentas y acceso con Google

El registro manual funciona contra la API sin configurar Google. El backend
crea `backend/data/gisam_state.db` automáticamente. Antes de iniciar la API,
configura una clave JWT privada de al menos 32 caracteres:

```powershell
$env:GISAM_JWT_SECRET = (python -c "import secrets; print(secrets.token_urlsafe(48))")
```

Para habilitar Google:

1. Crea los clientes OAuth de Android/iOS y un cliente web en Google Cloud
   Console. Registra el certificado SHA-1 de Android. La app móvil debe
   solicitar el ID token con el cliente web.
2. Configura el mismo ID web en el backend y en Flutter:

   ```powershell
   $env:GISAM_GOOGLE_CLIENT_ID = "<WEB_OAUTH_CLIENT_ID>"
   cd mobile
   flutter run `
     --dart-define=GOOGLE_SERVER_CLIENT_ID=<WEB_OAUTH_CLIENT_ID> `
     --dart-define=GOOGLE_IOS_CLIENT_ID=<IOS_OAUTH_CLIENT_ID>
   ```

Google autentica al usuario en el dispositivo y la API verifica el ID token
antes de crear/vincular la cuenta local. El backend nunca recibe ni almacena la
contraseña de Google.

## Spotify

1. Crea una aplicación en Spotify Developer Dashboard y registra como redirect
   URI `com.example.gisam_app://oauth` (o el valor que uses en la compilación).
2. Ejecuta con:

   ```powershell
   flutter run `
     --dart-define=SPOTIFY_CLIENT_ID=<SPOTIFY_CLIENT_ID> `
     --dart-define=SPOTIFY_REDIRECT_URI=com.example.gisam_app://oauth
   ```

3. Si cambias el esquema de redirección, actualízalo también en
   `android/app/build.gradle.kts` y `ios/Runner/Info.plist`.

GISAM solicita acceso de lectura a playlists privadas y guardadas; no guarda el
token de Spotify y abre cada playlist en la aplicación de Spotify.

## Backend

La URL por defecto es `http://10.0.2.2:8000` para el emulador Android. En un
teléfono físico, usa la IP local del PC con `--dart-define=GISAM_API_URL=...`.
El registro, el inicio de sesión y los endpoints de cuenta usan tokens propios
emitidos por FastAPI; configura `GISAM_JWT_SECRET` para habilitarlos. Google
requiere además `GISAM_GOOGLE_CLIENT_ID`. `/health` permanece público. El chat
requiere iniciar sesión con una cuenta GISAM.

GISAM es una herramienta de acompañamiento y bienestar; no sustituye atención
profesional ni realiza diagnósticos.
