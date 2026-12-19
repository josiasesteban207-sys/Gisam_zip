# GISAM | Diseño de memoria semántica y auditoría de amistades

**Fecha:** 19/12/2026  
**Rama de trabajo:** `felix/onyx-gemini-memory-audit`  
**Estado:** auditoría de código y propuesta técnica. No implica que la memoria semántica grupal esté implementada.

## 1. Hallazgos verificados en la rama

### Amistades

- Flutter ya incluye `mobile/lib/features/friends/friends_page.dart` con generación de QR, escaneo y entrada manual de UUID público.
- El QR generado usa el formato `GISAM:INVITE:<token>`; el backend `POST /friends/invite` crea un token firmado HMAC, con caducidad de 300 segundos.
- El token contiene el UUID público de GISAM, una huella SHA-256 del Firebase UID y expiración. No incluye el Firebase UID sin procesar ni el correo.
- `POST /friends/invite/accept` valida firma, expiración, cuenta existente y que la identidad Firebase siga correspondiendo al token. Después registra la amistad.
- Las cuentas tienen `gisam.accounts.public_uuid`, UUID estable y único, creado por la migración `20261211065538_gisam_qr_public_uuid.sql`.
- `POST /friends/link` acepta el UUID público y conserva compatibilidad con identificadores internos antiguos. La UI también tiene un campo para pegar el UUID.
- El código Flutter reconoce además el prefijo `GISAM:UUID:` al escanear, aunque el QR que genera actualmente la pantalla usa `GISAM:INVITE:`.
- El endpoint `/friends/link` crea la amistad recíproca directamente. No se observa en el flujo revisado un estado de solicitud pendiente ni una aceptación bilateral para el enlace por UUID. Esto debe decidirse antes de endurecer el flujo.
- El UID de Firebase no debe usarse como identificador público ni mostrarse en QR. El UUID público es la opción adecuada.

### Memoria semántica

- `backend/memoria.py` contiene una búsqueda semántica heredada que consulta registros sin un filtro de propietario/ámbito en `buscar_similar`; no debe conectarse a Gemini en su estado actual.
- `backend/memory/store.py` solo contiene una interfaz mínima y no implementa un repositorio persistente.
- La revisión previa encontró historial de chat en `gisam.chat_conversations` y `gisam.chat_messages`, pero eso no equivale a memoria semántica grupal.
- No se ha verificado una implementación persistente de grupos ni tablas de membresía de grupos en esta rama. La pantalla `community_page.dart` revisada almacena publicaciones localmente por cuenta; no es un sistema de grupos compartidos.

## 2. Modelo de aislamiento propuesto

Separar cuatro ámbitos sin recuperación cruzada:

1. **Personal:** propietario = una cuenta; nunca se comparte automáticamente.
2. **Amistad:** solo contexto explícitamente compartido entre las dos cuentas y con permiso vigente.
3. **Conversación privada:** ámbito = identificador de conversación y miembros autorizados.
4. **Grupo:** ámbito = identificador de grupo; solo mensajes/contexto de ese grupo y miembros autorizados.

Cada recuerdo debe incluir como mínimo:
- `scope_type` (personal, friendship, conversation o group)
- `scope_id`
- `created_by`
- `source_message_id` cuando proceda
- `content` o referencia segura al contenido
- `embedding` y `embedding_model`
- `visibility` / consentimiento aplicable
- `created_at`, `updated_at`, `deleted_at`

La búsqueda vectorial debe filtrar primero por ámbito autorizado en PostgreSQL, no recuperar globalmente y filtrar después en Python. RLS debe impedir lectura/escritura fuera de los ámbitos de membresía y permisos. El backend debe validar membresía y autorización en cada operación; no confiar en un `user_id` enviado por Flutter.

## 3. Reglas de producto y seguridad

- Gemini recibe solo recuerdos del ámbito de la conversación actual.
- Un recuerdo personal no se promueve a amistad o grupo sin consentimiento explícito.
- Un miembro nuevo no recibe automáticamente recuerdos privados anteriores; la política de historial compartido debe ser explícita.
- Al salir o ser expulsado un miembro, pierde acceso inmediato al ámbito. La política de retención/eliminación de recuerdos debe quedar definida y auditable.
- Revocar el permiso de memoria compartida debe impedir futuras recuperaciones; borrar un recuerdo debe eliminar también su embedding.
- No guardar por defecto datos sensibles de bienestar, salud o conversaciones privadas en memoria grupal. Requerir acción clara del usuario y controles de revisión/borrado.
- Probar intentos de acceso cruzado entre cuentas, amistades, conversaciones y grupos, incluidos IDs manipulados y miembros expulsados.

## 4. Próximos pasos de implementación

1. Inspeccionar el esquema real de Supabase, migraciones y políticas RLS antes de crear tablas.
2. Definir tablas de grupos, membresías y permisos de memoria solo si no existen ya.
3. Crear repositorio semántico con consultas vectoriales siempre acotadas por `scope_type` + `scope_id` y membresía.
4. Añadir endpoints autenticados para grupos, invitaciones, membresía y memoria.
5. Conectar Gemini únicamente al repositorio autorizado del ámbito actual.
6. Añadir pruebas de aislamiento, consentimiento, revocación, eliminación y cambio de cuenta.
7. Corregir el flujo de amistades para distinguir invitación/solicitud y aceptación, si el producto requiere consentimiento bilateral.

## 5. Estado de validación

Esta nota documenta inspección estática del código en la rama indicada. No se han ejecutado pruebas de integración contra Supabase/Firebase ni se ha confirmado el comportamiento en dispositivos. No declarar la memoria grupal implementada hasta completar migraciones, RLS, backend, Flutter y pruebas.
