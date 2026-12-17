# GISAM 2.0 - Implementación inicial

Fecha: 2026-12-04

## Decisiones aprobadas

- Dos espacios independientes: GISAM Bienestar y GISAM Estudia.
- Diario sincronizado con Supabase y cifrado de extremo a extremo.
- Cámara mediante sesión visible y voluntaria, nunca como captura oculta ni análisis automático continuo.

## Implementado

### Diario privado
- Tablas `gisam.diary_keyrings` y `gisam.diary_entries`.
- RLS activado; no hay permisos SELECT para `anon` ni `authenticated`; el backend usa su credencial secreta.
- La API obtiene el identificador de cuenta desde el token GISAM validado, nunca desde el cuerpo de la petición.
- Flutter cifra el texto localmente con AES-256-GCM.
- La llave de datos aleatoria vive solo en memoria durante la sesión desbloqueada y se envuelve con una frase de recuperación mediante PBKDF2-HMAC-SHA256.
- La frase de recuperación no se envía al servidor.
- Al cerrar el diario o pasar la aplicación a segundo plano, se elimina la llave de memoria y se vuelve a pedir la frase al abrirlo.
- Las entradas antiguas de SharedPreferences se importan solo si el usuario lo solicita; cada copia local se elimina únicamente después de confirmar su guardado cifrado en la nube.

### GISAM Estudia
- Nuevo servicio Gemini independiente de GISAM Bienestar.
- Endpoint autenticado `POST /study/chat`.
- Conversaciones separadas por cuenta y caché separada del módulo de Bienestar.
- Pantalla Flutter independiente con selector de asignatura.
- Acceso desde el encabezado de GISAM Bienestar.
- No recibe diario, contexto emocional ni datos de cámara.
- Acepta texto y fotografías opcionales de galería/cámara mediante `image_picker`.
- Comprende JPG, PNG y WEBP; comprime la captura en el móvil y aplica límite de 8 MB.
- La API valida base64, tamaño y MIME antes de enviar la imagen al tutor Gemini.
- El tutor describe lo legible, explica paso a paso y reconoce si la imagen está borrosa o cortada.
- La imagen no se guarda en el diario ni en tablas GISAM; se transmite al proveedor de IA para procesar la consulta.
- La pantalla muestra la imagen adjunta, permite retirarla y limpia mensajes/adjuntos al cambiar de cuenta.
- Endpoint autenticado `POST /study/reset` elimina el contexto conversacional Gemini en memoria para esa cuenta al iniciar una conversación nueva; el reinicio no afecta otras cuentas.

### Comunidad y aislamiento local
- El muro de momentos utiliza claves locales separadas por identificador de cuenta; al cambiar de cuenta no se muestran las publicaciones de la cuenta anterior.
- Las publicaciones antiguas guardadas bajo una clave global sin propietario se conservan intactas, pero no se muestran a ninguna cuenta para evitar atribuir o revelar contenido de otra persona.
- La interfaz indica claramente que el muro es personal, local a esta cuenta/dispositivo y no se sincroniza ni se comparte entre usuarios.
- Las publicaciones siguen guardadas en `SharedPreferences`: no están cifradas de extremo a extremo y no deben considerarse un diario seguro; el diario cifrado es un módulo separado.
- El campo de escritura tiene etiqueta accesible y la acción de me gusta expone su estado mediante semántica para lectores de pantalla.
- Pruebas widget verifican aislamiento entre cuentas, ocultación del contenido heredado sin propietario y persistencia bajo la cuenta activa.

### Compañeros del jardín
- Se añadieron Nube (coneja) y Pipo (pájaro) como dos mascotas originales dibujadas con CustomPainter, sin depender de imágenes externas ni rutas de assets inexistentes.
- Cada personaje tiene silueta, paleta, cara, accesorios y animación vectorial suave propia; admite reposo, paseo, comida, juego y baño. El descanso queda deshabilitado porque no existe una animación de sueño diseñada.
- Nube cuesta 35 monedas y Pipo 50; Michi sigue siendo la primera adopción gratuita. La propiedad y selección de mascotas siguen guardadas por cuenta mediante el sistema de economía existente.
- El parque activa las acciones de juego para los nuevos compañeros y mantiene el paseo limitado a la pantalla visible.
- Se añadieron pruebas de catálogo, acciones, renderizado vectorial, adopción, persistencia y aislamiento entre cuentas.

### Árbol y música
- El árbol ahora presenta cuatro etapas vinculadas al nivel del perfil: Semilla, Brote, Árbol joven y Árbol adulto.
- Semilla, Brote y Árbol joven se dibujan con ilustraciones vectoriales; Árbol adulto usa `assets/themes/inicio/Arbol.png`.
- La animación de pétalos aparece en las etapas de árbol joven y adulto.
- Spotify permite conectar la cuenta, cargar playlists, buscarlas por nombre y abrirlas en la app de Spotify. No se presenta como reproductor integrado.
- Al cambiar de cuenta se limpia el estado de Spotify y se detiene el temporizador de la sesión anterior.

### Cámara
- Pantalla de sesión con vista previa visible.
- Se detiene al salir de la pantalla o cuando la aplicación pasa a segundo plano.
- No captura ni analiza automáticamente. El usuario pulsa para analizar una imagen.
- La captura temporal se elimina después de leerla para enviarla al endpoint de visión.
- No es una herramienta de diagnóstico psicológico.

## Verificación

- Flutter Analyze: sin incidencias tras la integración de fotos en GISAM Estudia.
- Flutter Test: 24 pruebas aprobadas; incluye cobertura nueva para Nube y Pipo, renderizado/semántica de sprites, adopción, persistencia por cuenta y acciones del parque.
- Backend Pytest: 36 pruebas aprobadas, incluidas validaciones de imágenes inválidas, MIME, transferencia al tutor aislado y reinicio de contexto.
- APK debug recompilado después de los cambios de Comunidad y mascotas: `mobile/build/app/outputs/flutter-apk/app-debug.apk` (221.553.519 bytes; SHA-256 `B2AB9D896BD4B897942AD7364FA8ED842697A76348CC8A6ECD66FA56E1D28B12`). Instalación y apertura verificadas en `emulator-5554`.
- Smoke test Android: instalación de actualización y apertura correctas en el emulador `emulator-5554`; `gisam.app/.MainActivity` quedó como actividad visible y no se encontraron excepciones fatales recientes en Logcat.
- La instalación antigua `com.example.gisam_app` se dejó intacta para no eliminar datos de usuario; no se desinstaló ningún paquete.
- Supabase: ambas tablas del diario conservan RLS y acceso exclusivo backend. La auditoría de `gisam`, `gisi` y `public` encontró 15 avisos INFO de tablas con RLS sin políticas; ninguna de esas tablas concede privilegios de tabla a `anon` o `authenticated`. No se añadieron políticas amplias ni se abrió acceso cliente.
- Se creó `GISAM_SUPABASE_SECURITY_AUDIT_2026-12-04.md` con privilegios, políticas, hallazgos y decisiones.
- Se creó y verificó la migración `add_missing_foreign_key_indexes` con tres índices de claves foráneas; el advisory de claves foráneas sin índice desapareció. Los índices nuevos pueden aparecer como no utilizados mientras el volumen de datos siga bajo.
- Lectura de conexión backend a ambas tablas del diario: correcta, sin filas nuevas.
- La cámara de bienestar aún requiere validación en un dispositivo Android físico.

## Pendiente para la siguiente fase

1. Probar la cámara de bienestar en Android físico y comprobar permisos, orientación y ciclo de vida.
2. Hacer una prueba funcional de punta a punta con una fotografía real en GISAM Estudia y la API Gemini activa.
3. Confirmar si las tablas duplicadas de `gisi` y `public` siguen en uso antes de considerar una limpieza; no eliminar datos ni esquemas sin revisar dependencias.
4. Preparar sprites artísticos definitivos para las cuatro etapas del árbol si se quieren sustituir las ilustraciones vectoriales iniciales.
5. Continuar la revisión visual y de accesibilidad de las pantallas restantes, incluida una prueba con lector de pantalla.
6. Configurar y verificar el cliente OAuth de Google en servidor y Flutter; no inventar ni reutilizar credenciales no confirmadas.
7. Revisar una versión compatible de `mobile_scanner` para eliminar el aviso futuro del Kotlin Gradle Plugin sin romper el escáner.
8. Generar APK/AAB de release cuando Windows Application Control permita ejecutar las herramientas de compilación; no desactivar ni evadir esa protección.

## Administración GISAM

La aplicación incluye ahora un panel administrativo móvil, con indicadores de cuentas y búsqueda de usuarios, más cambio de roles mediante confirmación. La navegación solo muestra la sección a perfiles administradores. Las operaciones de gestión permanecen protegidas en FastAPI; las altas normales y las altas con Firebase/Google conservan el rol `usuario_regular`. El backend impide la auto-degradación y evita retirar el rol al último administrador. Para el primer administrador existe un script local de activación interactiva en `scripts/activar_primer_administrador.py`; no hay endpoint público de bootstrap.
