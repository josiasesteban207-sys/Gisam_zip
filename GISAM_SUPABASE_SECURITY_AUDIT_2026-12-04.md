# GISAM - Auditoría de seguridad y rendimiento de Supabase
Fecha: 2026-12-04
Proyecto: Gisam (wyzxpluaqafofzpxhpsw)

## Resumen de hallazgos

- Se inspeccionaron las tablas de los esquemas `gisam`, `gisi` y `public`.
- Todas las tablas observadas tienen RLS habilitado.
- Las tablas del esquema `gisam` no conceden permisos de tabla a `anon` ni a `authenticated`; el acceso de base de datos está reservado a `service_role`.
- En `gisi`, los roles `anon`, `authenticated` y `service_role` no tienen privilegios de esquema; no se debe habilitar acceso hasta confirmar si ese esquema sigue en uso.
- En `public`, `anon` y `authenticated` tienen USAGE de esquema, pero no privilegios de tabla sobre las tablas inspeccionadas. `service_role` sí tiene privilegios sobre las tablas de backend.
- `public.profiles` contiene políticas de SELECT y UPDATE limitadas a `auth.uid() = id`, pero actualmente los roles cliente no tienen privilegio SELECT/UPDATE sobre la tabla.
- No se encontraron políticas para 15 tablas, lo que genera avisos INFO de Supabase. La ausencia de políticas no habilita acceso por sí sola: las tablas siguen protegidas por RLS y por la ausencia de GRANT a roles cliente.

## Tablas con RLS y sin políticas (15 avisos INFO)

- `gisam.accounts`
- `gisam.diary_entries` (backend-only intencional)
- `gisam.diary_keyrings` (backend-only intencional)
- `gisam.friendships`
- `gisam.google_identities`
- `gisam.memoria`
- `gisam.missions`
- `gisam.profiles`
- `gisam.tree_state`
- `gisam.usuarios`
- `gisi.accounts`
- `gisi.google_identities`
- `public.accounts`
- `public.google_identities`
- `public.usuarios`

## Cambios de rendimiento aplicados

Se aplicó la migración `add_missing_foreign_key_indexes` para crear índices de soporte en tres columnas de claves foráneas que Supabase había señalado:

- `gisam.accounts(email)`
- `gisi.google_identities(account_id)`
- `public.google_identities(account_id)`

Los tres índices se verificaron en `pg_indexes`. El advisory de claves foráneas sin índice dejó de aparecer; el asesor de rendimiento ahora puede mostrar los índices nuevos como “unused” porque todavía no hay carga que los utilice. No se eliminaron índices existentes.

## Decisiones de seguridad

1. No se añadieron políticas RLS genéricas. Los identificadores de cuenta GISAM son propios de la API y no necesariamente equivalen a `auth.uid()`; una política basada en esa suposición podría bloquear operaciones válidas o permitir asociaciones incorrectas.
2. No se concedieron permisos a clientes en tablas de cuentas, contraseñas, identidades, amistades, misiones o memoria.
3. Antes de exponer cualquier tabla directamente a Flutter, definir propietario, operaciones necesarias, rol real de autenticación y pruebas cruzadas entre dos cuentas.
4. Revisar si `gisi` y las tablas duplicadas de `public` siguen siendo necesarias antes de archivarlas o retirarlas.
5. Los avisos RLS INFO restantes deben resolverse documentando el modelo backend-only o diseñando políticas específicas; no se deben silenciar con políticas `USING (true)`.

## Límites de esta auditoría

- Auditoría de metadatos, privilegios, políticas e índices; no es una prueba de penetración.
- No se modificaron datos de usuarios.
- No se cambiaron políticas RLS ni permisos de acceso de clientes.
- No se inspeccionaron valores privados ni hashes de contraseñas.
