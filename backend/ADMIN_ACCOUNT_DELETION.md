# GISAM: eliminación administrativa de cuentas

La eliminación está protegida por require_admin en FastAPI. Antes de borrar,
se impide eliminar la sesión administradora activa y se conserva al menos un
administrador. La interfaz exige escribir el correo exacto de la cuenta.

## Preparación obligatoria del servidor

1. Instala las dependencias del backend: pip install -r requirements.txt.
2. En Firebase Console, genera una clave de cuenta de servicio para el proyecto
   gisam-387a9 y guarda el JSON fuera del repositorio y fuera de mobile/.
3. Concede a esa cuenta de servicio permisos para administrar usuarios de
   Firebase Authentication (por ejemplo, el rol IAM Firebase Authentication Admin).
4. Configura GOOGLE_APPLICATION_CREDENTIALS con la ruta absoluta al JSON en
   el entorno del backend. No copies el JSON al APK ni lo subas a Git.
5. Ejecuta supabase/20261210_admin_account_deletion.sql en el SQL Editor del
   proyecto Supabase antes de desplegar/reiniciar la API.
6. Reinicia FastAPI y prueba con una cuenta de prueba no administradora.

El servidor elimina primero la identidad Firebase y luego ejecuta la limpieza
transaccional en Supabase. Si la segunda fase falla, el endpoint devuelve error
explícito y permite reintentar: una identidad Firebase ya inexistente se trata
como eliminada. Nunca se elimina la cuenta administradora que está usando el
panel ni la última cuenta administradora.
