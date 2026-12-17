# Configurar Firebase Admin para eliminar cuentas

La app usa Firebase Authentication para autenticar y el esquema `gisam` de Supabase
para perfiles y datos. El backend conserva el vínculo `accounts.firebase_uid`.

## 1. Crear la credencial del servidor

1. Abre Firebase Console y selecciona el proyecto `gisam-387a9`.
2. Entra en **Configuración del proyecto → Cuentas de servicio**.
3. Genera una clave privada nueva para el SDK Admin.
4. Guarda el JSON fuera del repositorio GISAM, por ejemplo:

   `%APPDATA%\GISAM\firebase-admin.json`

5. Protege el archivo para que solo tu usuario y el proceso del backend puedan leerlo.

No compartas ese JSON, no lo subas a GitHub, no lo pongas en Flutter y no lo envíes por el chat.

## 2. Configurar el backend

En `backend/.env`, agrega la ruta real del archivo:

```dotenv
FIREBASE_PROJECT_ID=gisam-387a9
FIREBASE_SERVICE_ACCOUNT_PATH=C:\Users\TU_USUARIO\AppData\Roaming\GISAM\firebase-admin.json
```

Usa una sola de estas opciones:

- `FIREBASE_SERVICE_ACCOUNT_PATH`: ruta al JSON local (recomendado para desarrollo).
- `FIREBASE_SERVICE_ACCOUNT_JSON`: JSON minificado desde un gestor de secretos.
- Application Default Credentials: para un servidor cloud con identidad de servicio configurada.

El backend inicializa Firebase Admin de forma diferida al ejecutar una eliminación. No necesita exponer credenciales a Flutter.

## 3. Reiniciar y verificar

1. Cierra las ventanas antiguas de FastAPI.
2. Inicia GISAM con `Corrido.bat`.
3. Verifica que el backend arranque sin errores.
4. Prueba la eliminación con una cuenta de prueba que no sea la cuenta administradora activa.
5. Comprueba en Firebase Authentication que la identidad desapareció y en Supabase que el procedimiento `gisam.delete_account_data` eliminó los datos relacionados.

La API elimina primero la identidad Firebase y luego ejecuta la limpieza transaccional en Supabase. Si la segunda fase falla, devuelve un error y permite reintentar: si Firebase ya no encuentra al usuario, la siguiente ejecución continúa con la limpieza.

## 4. Límites de seguridad

- No se permite eliminar la cuenta administradora de la sesión actual.
- No se elimina por correo cuando falta `firebase_uid`, para evitar borrar una identidad ajena que comparta o reutilice ese correo.
- No se puede eliminar al último administrador.
- La credencial de Admin SDK debe permanecer únicamente en el backend.
