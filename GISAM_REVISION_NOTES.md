# GISAM: revisión y correcciones

## Cambios incluidos

- Se conserva el proyecto y los recursos originales, incluyendo los modelos y archivos de datos.
- Chatbot: captura opcional con cámara y consentimiento previo; la imagen no se incorpora al historial de chat.
- Visión: el backend utiliza el analizador ONNX real y no una confianza fija simulada.
- QR: flujo de invitaciones con vencimiento y validación del lado servidor.
- Se corrigieron la firma del mock de ApiService, las rutas declaradas de assets, las comprobaciones `mounted` de Store y una interpolación de Game.
- El catálogo Flutter solo publica a Michi (gato), porque es la única mascota que cuenta con sprites reales en el proyecto original.

## Recursos de mascotas

El proyecto original contiene 15 PNG del gato Michi bajo `assets/themes/pets/mascotas/Gato/`. No contiene sprites de búho, perro, dragón o mono. Esas mascotas no se anuncian en el catálogo hasta incorporar sus paquetes gráficos reales. No se han creado imágenes vacías para ocultar errores.

## Configuración y validación pendiente

1. En `backend`, crea `.env` a partir de `.env.example` y configura secretos aleatorios propios.
2. Instala dependencias Python y Flutter con `pip install -r requirements.txt` y `flutter pub get`.
3. Ejecuta `flutter analyze` y `flutter test` desde `mobile`.
4. Prueba la cámara en un dispositivo físico con permisos concedidos y backend accesible.
5. La inferencia requiere `onnxruntime` y `backend/models/face_emotion.onnx`.

No se declara una compilación Flutter ni una prueba física de cámara como completada en este entorno.

## Plataforma de mascotas

- Se respaldó el estado previo en `GISAM_mascotas_backup_pre_redisenio.zip`.
- Se integró un coordinador de animaciones con prioridad del usuario, una acción en cola y descansos variables entre paseos de Michi.
- El parque dejó de cambiar de posición cada 850 ms; los paseos se interpolan. Reposo, caminar, comer y baño usan únicamente los frames originales disponibles.
- Sueño y juego todavía no cuentan con fotogramas: dormir se deshabilita y jugar conserva solo el contador temporal. La auditoría completa está en `GISAM_ASSETS_AUDIT.md` y el inventario en `GISAM_ASSETS_INVENTARIO.csv`.
- Validación de mascotas: `flutter pub get`, `flutter analyze` limpio, `flutter test` con 14 pruebas aprobadas y `flutter build apk --debug` completado. Sin dispositivo Android conectado para inspección visual en Android.


## Estabilizacion adicional - 02-12-2026

- Se creo una copia de seguridad del proyecto en `Documents\GISAM_BACKUP_20261202_112629`; incluye el codigo y los recursos, excluye `.env` y `google-services.json`; la base SQLite original tambien se copio por separado como `gisam_state.db.bak`.
- El progreso de perfil y misiones ahora se guarda en SQLite en tablas nuevas `api_progress` y `api_missions`; completar una mision es transaccional e idempotente por cuenta. No se modificaron ni migraron los registros historicos existentes.
- Las valoraciones util/no util se guardan en `api_feedback` sin guardar texto de conversacion.
- Se aislaron las sesiones Gemini por cuenta autenticada para evitar mezclar contexto entre usuarios; cache limitada a 64 sesiones y bloqueo por cuenta para serializar turnos. El historial permanece temporal en RAM, con maximo 100 mensajes por cuenta.
- Se endurecio la validacion JWT contra representaciones base64url no canonicas.
- Se valido la existencia de la cuenta destino antes de aceptar vinculos de amistad.
- Se retiro `crisis_detected: false`, porque no existia un detector real y el valor fijo podia dar una garantia falsa.
- Se corrigieron pruebas Python obsoletas para reflejar la implementacion Supabase actual; se agregaron pruebas de persistencia, aislamiento, rutas protegidas y limite del historial.
- Validacion de esta etapa: `python -m pytest -q backend/tests` (20 pruebas aprobadas), `flutter analyze` limpio y `flutter test` con 16 pruebas aprobadas. La compilacion APK debug de la etapa previa tambien fue correcta.
- Pendiente: Google OAuth no esta configurado (`GISAM_GOOGLE_CLIENT_ID` ausente en el entorno comprobado); no se ejecuto migracion real Supabase ni prueba fisica en Android. El borrador SQL sigue sin aplicarse.


## Cierre de auditoria - 02-12-2026

- Suite backend final: 19/19 pruebas aprobadas; `compileall` correcto.
- API real levantada temporalmente en puerto 8001: `/health` respondio correctamente, `/openapi.json` publico y `/profile/{id}` sin token devolvio 401. El proceso temporal se detuvo; no se dejo un servidor de prueba abierto.
- Flutter: `flutter analyze` limpio y `flutter test` 16/16 aprobadas. APK debug ya generado y verificado (181,454,635 bytes).
- APK release: bloqueado por Windows Application Control/WDAC al ejecutar `gen_snapshot.exe` y `font-subset.exe`. No se desactivo ninguna proteccion de Windows ni se intento evadirla.
- Arranque: `Corrido.bat` ya inicia solo FastAPI, espera `/health` y luego ejecuta Flutter; deja de lanzar el Flask antiguo. `backend/server.py` ahora escucha en 127.0.0.1 por defecto.
- Supabase: `SUPABASE_URL` corregida a URL base. Migracion `gisam_account_roles` aplicada y verificada. Registro/login siguen bloqueados por `PGRST106` hasta habilitar el esquema `gisam` de forma segura; no se migraron datos ni se crearon usuarios.
- Google OAuth sigue pendiente: no hay cliente OAuth web configurado en el servidor ni `GOOGLE_SERVER_CLIENT_ID` en la compilacion Flutter.
- Estado histórico previo al cierre de seguridad: se detectaron 6 tablas con RLS desactivado y 7 con RLS activado pero sin políticas. Este estado quedó corregido en la sección posterior «Cierre RLS y permisos Supabase».


## Ultima verificacion - 02-12-2026

- Suite Python final: 20/20; compilacion `compileall` correcta tambien desde el directorio `backend`.
- Flutter final despues de los cambios de interfaz: `flutter analyze` sin incidencias y `flutter test` 16/16.
- APK debug reconstruido correctamente en `mobile/build/app/outputs/flutter-apk/app-debug.apk` (181454635 bytes; SHA-256 `D7A50B95CAAB7A6DEC72EE2683B2439CA6D8195A0673F0AA6217AA203217ECED`).
- Google: el boton queda deshabilitado con aviso hasta que exista `GISAM_GOOGLE_CLIENT_ID`; `Corrido.bat` pasa el valor al `GOOGLE_SERVER_CLIENT_ID` de Flutter cuando se configure. Los mensajes de chat/amistades ya no dicen que se requiere Google, sino una cuenta GISAM.
- Backup verificado: `C:\Users\User\Documents\GISAM_BACKUP_20261202_112629`; incluye `gisam_state.db.bak`, no contiene `.env`. No existe metadata Git en la carpeta del proyecto.
- No queda ningun servidor de prueba escuchando en los puertos 8000 o 8001.

## Cierre RLS y permisos Supabase - 02-12-2026

- Migracion aplicada: `gisam_backend_only_rls_permissions`. RLS habilitado en las ocho tablas del esquema `gisam`; permisos de tabla y uso de esquema retirados a `PUBLIC`, `anon` y `authenticated`; acceso CRUD concedido unicamente a `service_role`.
- Las tablas heredadas duplicadas `public.accounts`, `public.google_identities`, `public.profiles` y `public.usuarios` mantienen RLS y ya no conceden permisos de tabla a `PUBLIC`, `anon` o `authenticated`.
- Se configuraron privilegios predeterminados para nuevas tablas de `gisam`: sin acceso para roles de cliente y CRUD para `service_role`.
- Migracion `gisam_postgrest_schema_exposure`: se agrego `gisam` a los esquemas PostgREST de `authenticator` y se notifico recarga de esquema. Se verifico desde el equipo local una consulta REST autenticada con la clave del servidor: HTTP 200 y resultado vacio, consistente con que no hay cuentas remotas.
- Verificacion PostgreSQL: `anon` y `authenticated` no tienen USAGE ni privilegios CRUD en `gisam`; `service_role` conserva USAGE y CRUD. Las ocho tablas tienen RLS habilitado.
- No se crearon politicas `auth.uid()`: GISAM usa JWT propio, no Supabase Auth. El diseno actual es backend-only; el cliente Flutter no debe consultar directamente las tablas Supabase ni recibir la clave secreta.
- El aviso Security Advisor `rls_disabled` queda resuelto. Permanecen avisos informativos `rls_enabled_no_policy`, intencionales para tablas privadas sin acceso de cliente. No se deben crear politicas abiertas para silenciar el aviso.
- El login/registro ya puede consultar el esquema por REST desde el backend. No se probo alta real de una cuenta para evitar crear datos de prueba en produccion. Google OAuth sigue pendiente de configurar.
- Se detecto y corrigio un detalle adicional: las secuencias `gisam.memoria_id_seq` y `gisam.missions_id_seq` ahora conceden USAGE/SELECT/UPDATE solo a `service_role`; `anon` y `authenticated` no tienen permisos. Los privilegios predeterminados de secuencias futuras tambien quedaron cerrados para roles de cliente.


## Mejora adicional de Comunidad y validación - 04-12-2026

- Se aisló el muro local de momentos por cuenta con claves `gisam_community_posts_v2_<accountId>`; los invitados usan un espacio separado.
- El contenido heredado de la clave global `gisam_community_posts_v1` se conserva sin modificar, pero no se presenta a ninguna cuenta porque no tiene propietario verificable.
- La pantalla ahora deja claro que el muro es personal, local a esta cuenta/dispositivo y no se comparte ni sincroniza. Se cambió el CTA de “Compartir” a “Guardar” para no sugerir publicación remota. El almacenamiento continúa en SharedPreferences y no está cifrado de extremo a extremo; no se presenta como diario seguro.
- Se añadió etiqueta visible al campo de texto y semántica accesible al control de me gusta.
- Pruebas nuevas: aislamiento entre dos cuentas, no exposición del contenido heredado sin propietario y guardado exclusivo en la cuenta activa.
- Validación final: `flutter analyze` limpio; `flutter test` 20/20; `python -m pytest -q tests` desde `backend` 36/36; `python -m compileall -q .` correcto.
- APK debug reconstruido (221.553.519 bytes; SHA-256 `ABB259A75D8637AE886BEC2CAAF736E2A052ECB14DD256E41564D7F334B59A0B`). Instalación y lanzamiento verificados en `emulator-5554`, sin excepción fatal reciente.
- Se crearon respaldos previos de `community_page.dart` y `gisam_shell.dart` con sello `20261204_222925`. El proyecto no contiene metadatos Git, por lo que estos respaldos permiten revertir los cambios puntuales.
- Pendiente: prueba visual/funcional de cámara en teléfono físico, consulta real de fotografía con Gemini activo y revisión completa de accesibilidad con lector de pantalla. No se alteraron datos de Supabase ni se desinstalaron paquetes Android antiguos.


## Dos nuevos compañeros del jardín - 04-12-2026

- Nube: coneja crema con orejas interiores rosadas, mejillas, collar de hoja y animación suave.
- Pipo: pájaro amarillo con cresta, ala, cola, pico y patitas, también animado.
- Los dos se dibujan con `CustomPainter` en `mobile/lib/core/gisam_pet_sprite.dart`; no requieren assets de imagen externos ni sprites faltantes.
- Se integraron al catálogo existente de `GisamEconomy`: Nube 35 monedas y Pipo 50. Michi conserva su adopción gratuita.
- La máquina de estados admite reposo, paseo, comida, juego y baño para ambos; paseo y acciones respetan la visibilidad del parque.
- El parque ya ejecuta la animación al pulsar Jugar y la descripción de bienvenida no está ligada a un animal específico.
- Pruebas añadidas: catálogo/acciones, adopción y restauración por cuenta, renderizado/semántica de ambos personajes y acción de juego.
- `flutter analyze` limpio; pruebas específicas de economía (9) y sprites vectoriales (2) aprobadas. Ejecutando suite completa y reconstrucción APK.

- Validación final de mascotas: `flutter analyze` sin incidencias; `flutter test` 24/24; APK debug compilado, instalado y lanzado correctamente en `emulator-5554`.
- APK actualizado: `mobile/build/app/outputs/flutter-apk/app-debug.apk` (221.553.519 bytes; SHA-256 `B2AB9D896BD4B897942AD7364FA8ED842697A76348CC8A6ECD66FA56E1D28B12`).

## Panel de administración GISAM (2026-12-04)

- Se añadió `mobile/lib/features/admin/admin_panel_page.dart` con métricas de cuentas, búsqueda y gestión de roles.
- La entrada Administración solo aparece cuando el perfil autenticado tiene `role=administrador`.
- `ApiService` incorpora las operaciones protegidas GET `/admin/users` y PATCH `/admin/users/{id}/role`.
- El backend impide la auto-degradación y protege al último administrador.
- Se añadió `scripts/activar_primer_administrador.py`: activación local interactiva del primer administrador, solo si todavía no existe ninguno. No se creó ningún administrador automáticamente.
- Estado observado en Supabase: 2 cuentas con rol `usuario_regular`, 0 administradores. La cuenta inicial debe ser elegida explícitamente.
- Validación: backend 39 pruebas aprobadas; Flutter analyze sin incidencias; Flutter test aprobado; APK debug generado e instalado en el emulador.
- APK: `mobile/build/app/outputs/flutter-apk/app-debug.apk`
- SHA-256: `3BDD619972273265BCA3A0B3F3061E94FD28FFBEEF14FAE439C6D150725107BF`


## Panel de administración GISAM (2026-12-04)

- Pantalla móvil `mobile/lib/features/admin/admin_panel_page.dart` integrada en el menú solo para cuentas cuyo perfil tiene rol `administrador`.
- Incluye resumen de cuentas, administradores y usuarios regulares; búsqueda por nombre/correo; cambio de rol con confirmación; actualización manual y recarga por gesto.
- Cliente móvil conectado a `GET /admin/users` y `PATCH /admin/users/{user_id}/role` mediante sesión autenticada.
- Backend protege las rutas con `require_admin`, impide que el administrador activo se quite su propio rol y protege al último administrador.
- Las cuentas nuevas se crean como `usuario_regular`. No se conceden privilegios desde el registro ni desde metadatos editables del cliente.
- Validación: `flutter analyze` limpio; `flutter test` aprobado; backend `pytest` 39/39; APK debug compilado, instalado y abierto en `emulator-5554`.
- APK: `mobile/build/app/outputs/flutter-apk/app-debug.apk`; SHA-256 `A64E4B7E466F5D23D307E393A99554F7F9B6FF8793FF0FE08A52B580C560D73A`.
- Estado de Supabase al verificar: 2 cuentas, 0 administradores, 2 usuarios regulares. Falta la activación explícita del primer administrador mediante `scripts/activar_primer_administrador.py`, tras confirmar el correo exacto de la cuenta propietaria.

## 2026-12-04 | Herramientas especiales del administrador

- Se agregó al panel de administración un bloque de herramientas especiales.
- El administrador puede activar/desactivar compras gratuitas de mascotas y fondos disponibles en la tienda.
- El modo de compras gratuitas se reinicia al cambiar de cuenta; no se hereda a cuentas regulares.
- Se agregó ajuste de nivel y XP para la propia cuenta administradora mediante `PATCH /admin/me/progress`.
- La ruta exige `require_admin` en el backend y toma el ID de la sesión autenticada; no acepta un ID de usuario desde el cliente.
- El cambio de nivel valida límites y XP requerido, y persiste en el almacén de progreso del backend (SQLite actual).
- Se agregó la opción de añadir monedas al jardín del administrador. La economía de tienda y monedas sigue usando el almacenamiento local de la app; no se presenta como sincronización Supabase.
- Verificación: backend `43 passed`; Flutter `flutter analyze` sin problemas; Flutter tests `24 passed`.
- APK debug compilado e instalado en `emulator-5554`; SHA-256: `4ECA55B001D2F525DF54C0B07D7706F96FDBCF9A6F0107733172F0A3DE2B9829`.
- API reiniciada y OpenAPI confirma `/admin/me/progress`.
- Advertencia pendiente: `mobile_scanner` todavía emite advertencia de compatibilidad KGP; no bloquea el build.

## 2026-12-05 | Migración Supabase: progreso, economía y administrador inicial

- Proyecto Supabase confirmado: `Gisam` (`wyzxpluaqafofzpxhpsw`).
- Migraciones aplicadas en Supabase:
  - `20261205051618_gisam_cloud_progress_and_economy`
  - `20261205051643_gisam_admin_economy_operations`
- Se guardaron los SQL correspondientes en `supabase/20261205051618_gisam_cloud_progress_and_economy.sql` y `supabase/20261205051643_gisam_admin_economy_operations.sql`.
- Progreso y misiones migrados desde `backend/data/gisam_state.db` para las dos cuentas existentes, manteniendo nivel, XP, agua, salud, felicidad y misiones completadas.
- API de progreso ahora usa `gisam.profiles`, `gisam.tree_state` y `gisam.missions`; las recompensas de misiones se aplican en una función transaccional e idempotente.
- Economía cloud añadida en `gisam.garden_economy`; eventos idempotentes en `gisam.garden_economy_events`.
- Acciones cloud: recompensa diaria (zona horaria America/Guayaquil), cuidado de mascota, compra de fondos, adopción y selección de mascotas/fondos, recompensas de minijuego con clave anti-duplicado.
- Los usuarios autenticados solo operan su cuenta a través del backend. La clave Supabase privilegiada permanece en el servidor.
- RLS activado en las tres tablas nuevas. Se revocaron permisos de lectura/escritura y ejecución RPC para `anon` y `authenticated`; se concedieron permisos solo a `service_role`. Comprobado con `has_table_privilege` y `has_function_privilege`.
- La primera carga de economía de cada cuenta importa una sola vez su caché local anterior, con límites y catálogo permitido. El estado cloud existente siempre prevalece. El indicador de compras gratuitas nunca se importa desde el cliente.
- Herramientas admin ahora usan endpoints protegidos: otorgar monedas, activar/desactivar compras gratuitas y ajustar el propio nivel/XP.
- Correo `madelinesamantha.admin@gmail.com` añadido a `gisam.admin_email_allowlist`. No hay cuenta GISAM registrada con ese correo todavía. El backend la promoverá solo después de un inicio de sesión Firebase verificado con esa dirección. Una cuenta existente con correo parecido no se modificó.
- Pruebas backend: 48 aprobadas. Flutter: 24 aprobadas. `flutter analyze`: sin problemas.
- Pruebas reales Supabase/API: importación inicial, compra exitosa, rechazo por saldo insuficiente, minijuego idempotente, misión transaccional, acceso admin denegado a usuario regular y limpieza de registros temporales.
- API reiniciada y OpenAPI confirma `/economy`, `/admin/economy/grant`, `/admin/me/progress`; versión `0.2.3`.
- APK debug compilado e instalado en `emulator-5554`. SHA-256: `7CE8EE6F1B8B728890D948000A2C477DBD3C043F335FBCCDE6FB5E279E1DDCCB`.
- Advertencias no bloqueantes: plugin `mobile_scanner` usa KGP antiguo; las pruebas reportan avisos deprecados de Starlette/Supabase SDK.

- Corrección final de minijuegos: cada ronda genera un identificador único apto para la clave idempotente de Supabase; se añadió prueba unitaria para evitar reutilizar el identificador fijo anterior.
- Verificación final posterior a ese ajuste: backend `51 passed`; Flutter `25 passed`; `flutter analyze` sin problemas; APK debug recompilado, instalado y abierto en el emulador.
- SHA-256 final del APK: `A963494CB538E8F2D888C2F74438FC45ACDA8F282FBC03E32D42B7673BECFF68`.

## 2026-12-05 · Renovación visual de GISAM

- Rediseño de la pantalla de inicio con cabecera verde bosque, bienvenida personalizada, indicador de monedas, progreso y bonsái como elemento principal.
- Nueva jerarquía visual para bienestar, mascotas y misiones; tarjetas con radios, espaciado y contraste consistentes.
- Actualización del tema Material 3: paleta bosque/salvia/rosa, superficies cálidas, botones, diálogos, campos y navegación.
- Navegación inferior renovada y acceso flotante al asistente.
- Se conservaron las operaciones y servicios existentes de cuenta, progreso, mascotas, misiones y economía Supabase.
- Verificación: `flutter analyze --no-pub` sin problemas; `flutter test --no-pub` con 25 tests aprobados; APK debug compilado correctamente.
- APK: `mobile/build/app/outputs/flutter-apk/app-debug.apk`
- SHA256: `6F895AC56854090EE9EBD1ED410662E017AA9C7EAFB19A0765CD24D4ABF996E5`
- No se instaló en emulador en esta sesión porque `adb devices` no detectó dispositivos conectados.

## 2026-12-05 · Segunda fase de identidad visual

- Perfil: cabecera de identidad en verde bosque/salvia, avatar enmarcado, texto de alto contraste, nivel/EXP legibles y tarjetas de estadísticas con superficies claras.
- Mascotas: portada verde bosque, tarjeta de racha/recompensa más limpia, panel del compañero con fondo suave y catálogo de adopción con tarjetas consistentes.
- Comunidad: portada con gradiente de marca y contraste mejorado; editor de momentos y publicaciones con superficies cálidas y bordes suaves. Se conserva la indicación de que el muro actual es local, privado y no sincronizado.
- Música: gradiente y panel de Spotify alineados a la paleta GISAM, manteniendo conexión Spotify, playlists y temporizador.
- Se preservaron flujos existentes, operaciones de economía y persistencia.
- Validación final: `flutter analyze --no-pub` sin problemas; `flutter test --no-pub` con 25 pruebas aprobadas; `flutter build apk --debug` exitoso.
- APK: `mobile/build/app/outputs/flutter-apk/app-debug.apk`
- SHA256: `D1D959088544F0511D857B9B0F0A5800B42327ED9F2F24C215AFF6674492B1FE`
