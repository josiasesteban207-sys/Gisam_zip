# GISAM: plan de migración Supabase

## Estado y límites aprobados

- El destino debe ser un proyecto Supabase nuevo y exclusivo para GISAM. `FLOPPI-STAGING` no es el destino.
- Se autorizó preparar el esquema y ejecutar este simulacro local, de solo lectura. No se ha creado proyecto, escrito SQL, creado usuario ni migrado datos remotamente.
- SQLite queda intacto. No se leen ni migran contraseñas o hashes scrypt.
- La migración real de datos queda pendiente de una autorización aparte. ONNX/modelo de visión es una tarea independiente.

## Inventario del origen

La base inspeccionada es `backend/data/gisam_state.db`. Se encontraron estas tablas y filas:

| Tabla SQLite | Filas | Destino propuesto |
| --- | ---: | --- |
| accounts | 2 | Supabase Auth requiere que cada usuario se registre/recupere de forma verificada; no se copian credenciales. `profiles` conserva el perfil con UUID nuevo. |
| profiles | 2 | `public.profiles` |
| tree_state | 2 | `public.tree_state` |
| missions | 8 | `public.missions` |
| friendships | 0 | `public.friendships` |
| google_identities | 0 | No se importan identidades externas; cualquier vinculación posterior ocurre en el flujo OAuth de Auth. |

Las preferencias de economía/mascota viven en `SharedPreferences` del móvil, no en la base SQLite; no entraron en el conteo ni en el simulacro. Se propone `economy_state` para sincronización futura con backend de confianza. No se encontraron tablas de chat/memoria, mascotas, logros, recordatorios o resultados para migrar. Los estados de árbol/misiones servidos desde memoria en `api.py` requieren una decisión de integración antes de activar sincronización.

## Simulacro local

Comando: `python scripts/dry_run_gisam_migration.py`.

- Filas existentes revisadas: 14 en total.
- Referencias huérfanas: 0 en los seis chequeos.
- Grupos de email duplicados tras normalizar: 0 (solo se expone el conteo, nunca emails).
- Cuentas que necesitarán alta/recuperación verificada en Supabase Auth: 2.
- Lectura de hashes/contraseñas: no. Mutaciones SQLite: 0. Escrituras Supabase: 0. Mapa UUID: no creado.
- `python -m unittest backend.tests.test_migration_dry_run`: 1 prueba aprobada; usó una base temporal sintética y verificó que sus bytes no cambian.

El simulacro informa integridad y conteos; no finge una migración ni valida PostgreSQL/RLS. No hay proyecto destino elegido/activo ni herramientas PostgreSQL locales, así que las políticas todavía no se han ejecutado contra un servidor.

## Esquema y seguridad propuestos

El borrador SQL está en [supabase/schema_draft.sql](supabase/schema_draft.sql) y **no se ha aplicado**. Contiene perfiles enlazados a `auth.users`, estado del árbol, misiones, amistades, economía futura y mapa privado de identificadores heredados. Conserva el ID antiguo de cuenta en el mapa privado que apunta al UUID de Auth; las misiones tienen una clave heredada única para permitir upsert repetible. Ninguna tabla debe ser legible/escribible por `anon`.

- `profiles`: usuario autenticado puede leer/crear/editar solo su perfil; lectura limitada del perfil de amistades aceptadas.
- `tree_state`, `missions`, `friendships`, `economy_state`: SELECT propio. No se concede escritura directa al cliente: progresos, recompensas y economía deben pasar por API de confianza con validación de propiedad y reglas de negocio.
- `gisam_private.legacy_id_map`: sin acceso de cliente; solo backend/migración con secreto de servidor y RLS.
- `GRANT` explícitos de mínimo privilegio junto a políticas RLS. El frontend nunca recibe la clave secreta.
- Integridad: FK a perfil/Auth, checks de rangos, PK/índices y cascadas de eliminación acordes al usuario.

El estado actual de amistades solo usa `accepted`; antes de soportar solicitudes pendientes habrá que ampliar modelo y política. Los IDs autoincrementales de misiones se vuelven UUID de usuario + clave heredada interna/privada durante la importación; no exponer ni reutilizar IDs antiguos como autoridad.

## Procedimiento idempotente propuesto (no ejecutado)

1. Cada usuario resuelve su cuenta mediante alta o restablecimiento de contraseña de Supabase Auth y verificación de correo. Los hashes scrypt permanecen únicamente en el SQLite legado, que se conserva.
2. Un proceso de backend lee SQLite en modo `ro`, obtiene el UUID Auth ya verificado, y prepara una tabla privada de correspondencia `legacy_id → auth UUID`.
3. Para cada usuario, importa perfil, árbol y misiones con `INSERT ... ON CONFLICT` por clave estable. La relación es desde el ID legado solo a través de la tabla privada; nunca se acepta un UUID arbitrario del cliente.
4. Importa amistades preservando dirección/estado si existen. Las identidades Google se vuelven a vincular por OAuth; hoy hay cero.
5. Ejecuta comparación por tabla (conteos, claves, campos normalizados), revisa diferencias y repite el upsert sin duplicar. Conserva copia de SQLite y registra un manifiesto sin PII.
6. Solo tras aprobación expresa se habilita la migración real. Nunca se borra ni modifica SQLite como parte de este procedimiento.

## Plan de validación antes de activar

1. Crear el proyecto exclusivo GISAM dentro de la organización que indique el usuario, luego revisar configuración/backup y confirmar ausencia de datos previos.
2. Presentar el SQL final y migración formal; revisar grants, RLS y comportamiento de borrado/cuenta.
3. Aplicar el esquema solo tras autorización explícita.
4. Con tres usuarios de prueba sintéticos, comprobar: lectura propia, no lectura cruzada, perfil de amistad permitido, rechazo de suplantación de `user_id`, escrituras económicas/progresos bloqueadas al cliente, acceso `anon` denegado y limpieza de fixtures.
5. Ejecutar auditoría de esquema/políticas en Supabase y comparar resultados; luego solicitar aprobación separada para importar datos reales.
6. Tras backend Auth/RLS listo, integrar Flutter con `supabase_flutter` estable compatible con el SDK fijado por el proyecto; las claves secretas solo en servidor. El flujo de recuperación de contraseña sustituye las contraseñas antiguas.

## Bloqueos de ejecución remota

El conector actualmente muestra una organización conectada y `FLOPPI-STAGING` (inactivo), pero no se ha elegido organización para GISAM. No se eligió región ni tamaño de cómputo ni se cotizó el nuevo proyecto. La CLI de Supabase, PostgreSQL y Docker no están instalados en el entorno. Por ello no se puede afirmar que el SQL compila en PostgreSQL ni reportar resultados reales de aislamiento; el simulacro actual es solamente local.

## ONNX

Queda fuera de este cambio. No reemplazar, fabricar ni simular el modelo; su procedencia/validez debe tratarse como una investigación independiente.


## Actualizacion posterior a la estabilizacion (02-12-2026)

La API ahora guarda el progreso de la aplicacion y las valoraciones en tres tablas locales nuevas: `api_progress`, `api_missions` y `api_feedback`, dentro de `backend/data/gisam_state.db`. Estas tablas se crean de forma aditiva cuando se utiliza el perfil, las misiones o las valoraciones. Las recompensas de misiones se aplican una sola vez por cuenta y clave de mision, dentro de una transaccion SQLite.

Estas tablas **no forman parte** del borrador `supabase/schema_draft.sql` ni de los 14 registros del inventario legado. El simulacro ahora las informa por separado en `runtime_local_counts_not_in_legacy_migration`. Antes de una migracion real se debe decidir si se migran, disenar sus tablas PostgreSQL y politicas RLS, probar aislamiento entre cuentas y verificar conteos. No se ha aplicado SQL ni se ha escrito en Supabase durante esta estabilizacion.

La conversacion Gemini ahora usa una instancia independiente por cuenta autenticada, con limite de sesiones en memoria. El historial del chat sigue siendo temporal en RAM y se descarta al reiniciar o al desalojar una sesion; no se persiste contenido emocional sin una decision explicita de privacidad y consentimiento. La API ya no devuelve un indicador fijo `crisis_detected=false`; GISAM no debe presentarse como detector clinico de crisis.

La API valida que la cuenta destino de una amistad exista antes de crear el vinculo. El endpoint de valoraciones guarda solamente la cuenta autenticada y el indicador util/no util, no el contenido del chat.


## Estado remoto de Supabase al cierre

- Migracion aplicada: `20261202164153` / `gisam_account_roles`. Verificado que `gisam.accounts.role` existe, tiene default `usuario_regular` y CHECK para `administrador`/`usuario_regular`.
- Estado histórico: el backend recibía `PGRST106` porque `gisam` aún no estaba expuesto. Quedó resuelto con la migración `gisam_postgrest_schema_exposure` y la recarga de caché de PostgREST; la consulta REST autenticada devolvió HTTP 200.
- Estado histórico de auditoría: seis tablas `gisam` tenían RLS desactivado. Se corrigió después mediante `gisam_backend_only_rls_permissions`; la verificación posterior confirmó RLS habilitado y ausencia de privilegios para roles de cliente.
- La arquitectura fue revisada: GISAM usa JWT propio y un cliente Supabase de servidor con clave secreta; no usa Supabase Auth para identificar usuarios. Por ello no corresponden politicas `auth.uid()` en las tablas de cuentas/progreso. El acceso elegido es backend-only: `service_role` en servidor y ningun permiso de tabla/esquema para roles de cliente.
- Migracion aplicada: `gisam_backend_only_rls_permissions`. RLS habilitado en las ocho tablas de `gisam`; revocados privilegios a `PUBLIC`, `anon` y `authenticated`; CRUD otorgado a `service_role`. Se cerraron los permisos de las cuatro tablas duplicadas de `public` y se establecieron privilegios predeterminados seguros.
- Migracion aplicada: `gisam_postgrest_schema_exposure`. Se agrego `gisam` a los esquemas PostgREST de `authenticator`; se notifico recarga de esquema. Verificacion desde el equipo local: endpoint REST de `gisam.accounts` respondio HTTP 200 con clave de servidor, sin filas existentes.
- Verificacion de permisos: `anon` y `authenticated` carecen de USAGE sobre `gisam` y de SELECT/INSERT/UPDATE/DELETE en sus tablas; `service_role` conserva el acceso requerido. No se crearon politicas abiertas para ocultar los avisos del Security Advisor.
- El aviso critico `rls_disabled` fue resuelto. Los avisos informativos `rls_enabled_no_policy` son esperados para el modelo backend-only y no deben resolverse otorgando acceso al cliente.
- No se crearon cuentas ni se migraron datos. No se ejecuto un registro real de prueba en produccion. Google OAuth sigue pendiente de credenciales.
- Si en el futuro se migra el cliente Flutter a Supabase Auth y acceso directo, se deberan disenar politicas por tabla basadas en el UUID verificado de Auth, probar aislamiento entre usuarios y retirar el modelo backend-only solo despues de esa validacion.
- El backend ahora transforma `PGRST106`/`PGRST125` en errores 503 con instrucciones claras en lugar de errores genericos.
