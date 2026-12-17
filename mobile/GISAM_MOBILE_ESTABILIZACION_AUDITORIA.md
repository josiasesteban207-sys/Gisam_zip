# GISAM Mobile: auditoría y estabilización funcional

## Alcance

Auditoría del proyecto Flutter original en `mobile/`. GISAM Web no fue inspeccionado ni modificado. El texto de solicitud recibido se corta en “Cómo se sincron…”, por lo que este informe cubre los objetivos visibles. No se inspeccionaron filas de usuarios ni secretos.

## Diagnóstico verificado

### Memoria conversacional — ALTO

- **Comprobado:** los mensajes visibles se guardan solo en la lista de estado del widget `ChatbotPage`; Flutter no restaura el historial al abrir el chat.
- **Comprobado:** el contrato FastAPI expone `GET /history/{user_id}`, pero la app Flutter no lo invoca.
- **Comprobado en el servicio integrado:** FastAPI mantiene `HISTORY` en memoria de proceso. Se pierde al reiniciarse el backend; no es memoria durable ni modo offline.
- **Comprobado:** la función legacy de memoria basada en Supabase no está integrada en Flutter ni en el flujo de chat revisado. El cliente móvil tampoco incluye `supabase_flutter` ni configuración Supabase.
- **Recomendación:** completar persistencia segura y recuperación por usuario en el backend antes de llamarlo “memoria” durable. Definir consentimiento, retención, exportación y borrado, ya que son conversaciones personales. No guardar una segunda copia local sin política de privacidad acordada.

### Cambio de cuenta durante el chat — ALTO (corregido en Flutter)

- **Comprobado:** el `IndexedStack` conserva viva la pantalla del chat; su lista anterior podía seguir visible al cambiar de cuenta.
- **Comprobado:** una petición de chat en curso consultaba `userId` otra vez al registrar la misión y sincronizar el perfil, lo cual podía cruzarse con un cambio de cuenta.
- **Corrección:** el chat ahora vincula la recompensa a la cuenta que inició la petición; no actualiza el perfil de la cuenta nueva con una respuesta tardía. El widget limpia mensajes temporales, borrador, señal de cámara y valoración al cambiar de usuario, e ignora resultados tardíos.

### Cámara en el chat — MEDIO (mejorado en Flutter)

- **Comprobado:** se usa `image_picker` con fuente cámara; hay aviso de consentimiento antes de abrirla. La foto se reduce a 1280 px/calidad 78 y se envía al endpoint `/vision/emotion` como Base64.
- **Comprobado:** Android declara `CAMERA` y uso opcional; iOS declara `NSCameraUsageDescription`.
- **Corrección:** los errores de permiso se muestran con instrucciones para revisar Ajustes y los errores técnicos ya no se exponen como texto crudo al usuario.
- **Límite:** no se pudo comprobar el cuadro de permiso en un dispositivo real en este entorno. El usuario puede continuar el chat sin cámara. No se añadió dependencia de permisos.

### Supabase — ALTO / pendiente de entorno

- **Comprobado en Flutter:** no hay paquete, URL, clave pública ni llamadas de Supabase; autenticación y API van por FastAPI propio. El almacenamiento seguro del móvil guarda el token y datos resumidos de sesión.
- **No verificable desde este entorno:** la conexión Supabase disponible no lista un proyecto llamado GISAM; por lo tanto no se inspeccionaron esquemas, RLS, Auth ni políticas remotas. `FLOPPI-STAGING` no se consultó.
- **Recomendación:** no configurar el cliente con una clave secreta. Antes de migrar autenticación, confirmar proyecto GISAM y cerrar el contrato JWT entre Flutter, FastAPI y Supabase Auth.

### Conectividad y errores — MEDIO

- **Comprobado:** la URL predeterminada de API es `http://10.0.2.2:8000`, adecuada para el emulador Android; un teléfono físico necesita compilar con `GISAM_API_URL` apuntando al backend alcanzable.
- **Comprobado:** no hay cola offline para chat. El progreso de invitado/economía usa preferencias locales, mientras que perfiles y funciones autenticadas dependen del backend.
- **Recomendación:** configurar base URL por entorno y verificar el backend al iniciar sesión; diseñar una cola offline solo para operaciones idempotentes y no guardar conversaciones sensibles en texto plano.

## Plan de corrección por etapas

1. **Completado en esta fase Flutter:** aislar el estado del chat al cambiar de cuenta, fijar la cuenta de una petición en curso y mejorar la respuesta a errores de permiso de cámara.
2. **Bloqueado por configuración:** conectar el proyecto GISAM real, auditar RLS/Auth, y definir si Flutter habla con Supabase directamente bajo RLS o exclusivamente con FastAPI.
3. **Requiere backend:** persistir historial por identidad autenticada, restaurarlo de forma segura, gestionar eliminación/retención y pasar contexto previo al modelo solo con reglas de privacidad explícitas.
4. **Validación en dispositivo:** Android con permiso concedido/denegado y denegado permanentemente; cámara cancelada; red desconectada; usuario cambia durante captura/chat.

## Validación local

- `flutter analyze`: sin incidencias.
- `flutter test`: 16 pruebas aprobadas, incluidas pruebas para aislar el historial visible al cambiar de cuenta y para asociar una respuesta tardía a la cuenta que la inició.
- No se ejecutó compilación Android ni prueba visual/cámara en hardware; no se declara verificada.
