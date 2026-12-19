import 'package:flutter/material.dart';

import '../../core/gisam_controller.dart';
import '../../core/gisam_response.dart';
import '../../core/services/support_location_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'camera_session_page.dart';

class ChatbotPage extends StatefulWidget {
  final GisamController controller;
  final Future<void> Function()? onSignIn;

  const ChatbotPage({
    super.key,
    required this.controller,
    this.onSignIn,
  });

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _messages = <_ChatMessage>[];
  bool _loading = false;
  bool _signingIn = false;
  bool _canRate = false;
  bool _cameraLoading = false;
  bool _supportLoading = false;
  String? _cameraEmotion;
  double _cameraConfidence = 0.0;
  int _accountGeneration = 0;
  String? _conversationId;
  bool _historyLoading = false;
  late String _activeUserId;

  @override
  void initState() {
    super.initState();
    _activeUserId = widget.controller.userId;
    // Restore the latest server-side conversation after the authenticated
    // account is available. The API scopes this list to the bearer-token owner.
    if (!_requiresAccount) {
      Future<void>.microtask(_restoreLatestConversation);
    }
  }

  @override
  void didUpdateWidget(covariant ChatbotPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextUserId = widget.controller.userId;
    if (_activeUserId == nextUserId) return;
    _activeUserId = nextUserId;

    // The chat screen is kept alive by the app's IndexedStack. Clear its
    // account-scoped draft and transient messages when the active account
    // changes so one person cannot see another person's conversation.
    _accountGeneration++;
    _messages.clear();
    _conversationId = null;
    _textController.clear();
    _loading = false;
    _signingIn = false;
    _canRate = false;
    _cameraLoading = false;
    _cameraEmotion = null;
    _cameraConfidence = 0.0;
    if (!_requiresAccount) {
      Future<void>.microtask(_restoreLatestConversation);
    }
  }

  bool get _requiresAccount => widget.controller.userId == 'usuario_demo';

  Future<void> _signIn() async {
    final signIn = widget.onSignIn;
    if (signIn == null || _signingIn) return;
    setState(() => _signingIn = true);
    try {
      await signIn();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo iniciar sesión: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }


  Future<void> _findSupport() async {
    if (_supportLoading) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Buscar recursos de ayuda'),
        content: const Text(
          'GISAM solicitar\u00e1 tu ubicaci\u00f3n una sola vez. Para identificar tu '
          'zona aproximada, enviar\u00e1 coordenadas redondeadas a OpenStreetMap '
          '(Nominatim). Las coordenadas se comparten con ese servicio para '
          'resolver la zona, pero no se guardan en GISAM ni se env\u00edan al chat '
          'de IA. Puedes cancelar o continuar sin GPS y consultar los contactos '
          'nacionales.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    setState(() => _supportLoading = true);
    SupportLocationResult? location;
    String? notice;
    final service = SupportLocationService();
    try {
      location = await service.locate();
    } catch (error) {
      notice = error.toString();
    } finally {
      service.dispose();
      if (mounted) setState(() => _supportLoading = false);
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Contactos de ayuda en Ecuador',
                    style: Theme.of(sheetContext).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (location != null) ...[
                  Text('Zona aproximada: ${location.areaLabel}',
                      style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w700)),
                  Text(
                    'Precisi\u00f3n GPS aproximada: ${location.accuracyMeters.round()} m',
                    style: Theme.of(sheetContext).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                ] else ...[
                  Text(
                    notice ?? 'No se pudo determinar tu ubicaci\u00f3n.',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                ],
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.emergency_rounded, color: colors.error),
                  title: const Text('ECU 911'),
                  subtitle: const Text(
                    'Emergencias. Atenci\u00f3n nacional, gratuita y permanente.',
                  ),
                  trailing: FilledButton(
                    onPressed: () => launchUrl(Uri(scheme: 'tel', path: '911')),
                    child: const Text('Llamar'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.support_agent, color: colors.primary),
                  title: const Text('MSP 171, opci\u00f3n 6'),
                  subtitle: const Text(
                    'Servicio gratuito de atenci\u00f3n en salud mental e intervenci\u00f3n en crisis. '
                    'Al llamar al 171, selecciona la opci\u00f3n 6.',
                  ),
                  trailing: OutlinedButton(
                    onPressed: () => launchUrl(Uri(scheme: 'tel', path: '171')),
                    child: const Text('Llamar'),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'La llamada solo se inicia si pulsas el bot\u00f3n. GISAM no '
                  'contacta a emergencias ni comparte tu ubicaci\u00f3n autom\u00e1ticamente.',
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
                if (location != null)
                  const Text(
                    'Geocodificaci\u00f3n: \u00a9 OpenStreetMap contributors (Nominatim).',
                    style: TextStyle(fontSize: 10),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => launchUrl(Uri.parse(
                        'https://www.ecu911.gob.ec/gestion-de-la-atencion-de-emergencias/',
                      )),
                      child: const Text('Fuente ECU 911'),
                    ),
                    TextButton(
                      onPressed: () => launchUrl(Uri.parse(
                        'https://www.salud.gob.ec/la-prevencion-del-suicidio-en-ecuador-una-prioridad-para-el-gobierno-nacional/',
                      )),
                      child: const Text('Fuente MSP'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _send() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _loading || _requiresAccount) return;
    final requestGeneration = _accountGeneration;

    final assistantIndex = _messages.length + 1;
    setState(() {
      _messages.add(_ChatMessage(text: text, isUser: true));
      _messages.add(const _ChatMessage(text: '', isUser: false));
      _textController.clear();
      _loading = true;
    });
    _scrollToLatest();

    try {
      final data = await widget.controller.chatStream(
        text,
        emotion: _cameraEmotion,
        emotionConfidence: _cameraConfidence,
        conversationId: _conversationId,
        onChunk: (chunk) {
          if (!mounted || requestGeneration != _accountGeneration) return;
          setState(() {
            final previous = _messages[assistantIndex].text;
            _messages[assistantIndex] = _ChatMessage(
              text: '$previous$chunk',
              isUser: false,
            );
          });
          _scrollToLatest();
        },
      );
      if (!mounted || requestGeneration != _accountGeneration) return;
      _cameraEmotion = null;
      _cameraConfidence = 0.0;
      final llm = data['llm'];
      final metrics = data['metrics'];
      final timing = metrics is Map<String, dynamic>
          ? 'Primer texto: ${metrics['time_to_first_chunk_ms'] ?? '—'} ms · Total: ${metrics['total_ms'] ?? '—'} ms'
          : null;
      final returnedConversationId = data['conversation_id']?.toString();
      setState(() {
        if (returnedConversationId != null &&
            returnedConversationId.isNotEmpty) {
          _conversationId = returnedConversationId;
        }
        _messages[assistantIndex] = _ChatMessage(
          text: data['response']?.toString() ?? _messages[assistantIndex].text,
          isUser: false,
          emotion: data['emotion']?.toString(),
          model: llm is Map<String, dynamic> ? llm['model']?.toString() : null,
          timing: timing,
          persistenceWarning: data['persistence_warning']?.toString(),
        );
        _canRate = true;
      });
      _scrollToLatest();
    } catch (error) {
      if (!mounted || requestGeneration != _accountGeneration) return;
      _cameraEmotion = null;
      _cameraConfidence = 0.0;
      setState(() {
        _messages[assistantIndex] = _ChatMessage(
          text: 'No se pudo conectar con la IA. Comprueba que el servidor '
              'GISAM esté activo y que la URL de la API sea accesible.\\n\\n'
              'Detalle: $error',
          isUser: false,
          isError: true,
        );
      });
      _scrollToLatest();
    } finally {
      if (mounted && requestGeneration == _accountGeneration) {
        setState(() => _loading = false);
      }
    }
  }

  void _startNewConversation() {
    if (_loading) return;
    setState(() {
      _conversationId = null;
      _messages.clear();
      _canRate = false;
      _textController.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Conversación nueva lista.')),
    );
  }

  Future<void> _restoreConversation(String conversationId) async {
    final generation = _accountGeneration;
    setState(() => _historyLoading = true);
    try {
      final conversation =
          await widget.controller.api.getChatConversation(conversationId);
      if (!mounted || generation != _accountGeneration) return;
      final rows = conversation['messages'] as List<dynamic>? ?? const [];
      final restored = <_ChatMessage>[];
      for (final row in rows) {
        if (row is! Map<String, dynamic>) continue;
        final role = row['role']?.toString();
        final content = row['content']?.toString() ?? '';
        if (content.isEmpty || (role != 'user' && role != 'assistant')) {
          continue;
        }
        restored.add(_ChatMessage(text: content, isUser: role == 'user'));
      }
      setState(() {
        _conversationId = conversationId;
        _messages
          ..clear()
          ..addAll(restored);
        _canRate = false;
      });
      _scrollToLatest();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo abrir el chat: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _historyLoading = false);
    }
  }

  Future<void> _restoreLatestConversation() async {
    if (!mounted ||
        _requiresAccount ||
        _historyLoading ||
        _conversationId != null ||
        _messages.isNotEmpty) {
      return;
    }

    final generation = _accountGeneration;
    try {
      final items = await widget.controller.api.getChatConversations();
      if (!mounted || generation != _accountGeneration) return;
      if (items.isEmpty) return;

      // The API orders conversations by updated_at descending.
      final latestId = items.first['id']?.toString();
      if (latestId == null || latestId.isEmpty) return;
      await _restoreConversation(latestId);
    } catch (error) {
      if (mounted && generation == _accountGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo restaurar la conversación anterior. Puedes abrir el historial para reintentarlo.'),
          ),
        );
      }
    }
  }

  Future<void> _openHistory() async {
    if (_historyLoading) return;
    setState(() => _historyLoading = true);
    List<Map<String, dynamic>> items = [];
    try {
      items = await widget.controller.api.getChatConversations();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo cargar el historial: $error')),
        );
      }
      if (mounted) setState(() => _historyLoading = false);
      return;
    }
    if (!mounted) return;
    setState(() => _historyLoading = false);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, refreshSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * .72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Tus conversaciones',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w800)),
                      ),
                      Text(items.length.toString()),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: items.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.forum_outlined, size: 42),
                                SizedBox(height: 12),
                                Text(
                                    'Todavía no tienes conversaciones guardadas.'),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1, indent: 68),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            final id = item['id']?.toString() ?? '';
                            final title =
                                item['title']?.toString() ?? 'Conversación';
                            final date = DateTime.tryParse(
                                item['updated_at']?.toString() ?? '');
                            final localDate = date?.toLocal();
                            final subtitle = localDate == null
                                ? 'Conversación guardada'
                                : '${localDate.day.toString().padLeft(2, '0')}/${localDate.month.toString().padLeft(2, '0')}/${localDate.year}';
                            return ListTile(
                              leading: const CircleAvatar(
                                  child: Icon(Icons.chat_bubble_outline)),
                              title: Text(title,
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(subtitle),
                              onTap: id.isEmpty
                                  ? null
                                  : () {
                                      Navigator.pop(sheetContext);
                                      _restoreConversation(id);
                                    },
                              trailing: IconButton(
                                tooltip: 'Eliminar conversación',
                                icon: const Icon(Icons.delete_outline_rounded),
                                onPressed: id.isEmpty
                                    ? null
                                    : () async {
                                        final confirm = await showDialog<bool>(
                                          context: sheetContext,
                                          builder: (dialogContext) =>
                                              AlertDialog(
                                            title: const Text(
                                                'Eliminar conversación'),
                                            content: const Text(
                                                'Se eliminarán sus mensajes guardados. Esta acción no se puede deshacer.'),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(
                                                    dialogContext, false),
                                                child: const Text('Cancelar'),
                                              ),
                                              FilledButton(
                                                onPressed: () => Navigator.pop(
                                                    dialogContext, true),
                                                child: const Text('Eliminar'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirm != true) return;
                                        try {
                                          await widget.controller.api
                                              .deleteChatConversation(id);
                                          items.removeAt(index);
                                          refreshSheet(() {});
                                          if (_conversationId == id &&
                                              mounted) {
                                            setState(() {
                                              _conversationId = null;
                                              _messages.clear();
                                              _canRate = false;
                                            });
                                          }
                                        } catch (error) {
                                          if (mounted) {
                                            ScaffoldMessenger.of(this.context)
                                                .showSnackBar(
                                              SnackBar(
                                                  content: Text(
                                                      'No se pudo eliminar: $error')),
                                            );
                                          }
                                        }
                                      },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _analyzeWithCamera() async {
    if (_cameraLoading || _loading || _requiresAccount) return;

    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sesión opcional de cámara'),
        content: const Text(
          'Se abrirá una pantalla con vista previa visible. La cámara se detiene '
          'al salir o cuando GISAM pasa a segundo plano. No hay análisis automático: '
          'solo se analiza una imagen cuando pulsas el botón. La señal es orientativa, '
          'no un diagnóstico, y puedes continuar sin cámara.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Iniciar sesión'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    final requestGeneration = _accountGeneration;
    setState(() => _cameraLoading = true);
    try {
      final result = await Navigator.of(context).push<Map<String, dynamic>>(
        MaterialPageRoute(
          builder: (_) => CameraSessionPage(controller: widget.controller),
        ),
      );
      if (!mounted ||
          requestGeneration != _accountGeneration ||
          result == null) {
        return;
      }

      final detected = result['face_detected'] == true;
      final valid = result['valid'] == true;
      final emotion = result['emotion']?.toString() ?? 'neutral';
      _cameraEmotion = detected && valid ? emotion : null;
      _cameraConfidence = detected && valid
          ? (result['confidence'] as num?)?.toDouble() ?? 0.0
          : 0.0;

      final explanation = !detected
          ? 'No se detectó un rostro claro. Puedes seguir conversando normalmente.'
          : !valid
              ? 'La imagen no produjo una señal suficientemente consistente. Puedes continuar sin cámara.'
              : 'Señal orientativa estimada: $emotion. No determina cómo te sientes. '
                  'Si escribes un mensaje, puedes permitir que GISAM use esta pista como contexto opcional.';

      setState(() {
        _messages.add(_ChatMessage(text: explanation, isUser: false));
      });
      _scrollToLatest();
    } catch (error) {
      if (!mounted || requestGeneration != _accountGeneration) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo abrir la sesión de cámara: $error')),
      );
    } finally {
      if (mounted && requestGeneration == _accountGeneration) {
        setState(() => _cameraLoading = false);
      }
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _rate(bool useful) async {
    try {
      await widget.controller.api
          .sendFeedback(widget.controller.userId, useful);
      if (mounted) setState(() => _canRate = false);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo enviar tu opinión: $error')),
        );
      }
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: colors.primaryContainer,
                  child: Icon(Icons.auto_awesome, color: colors.primary),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GISAM Bienestar',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text('Acompañamiento y reflexión personal'),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.circle, size: 8, color: colors.primary),
                      const SizedBox(width: 6),
                      const Text(
                        'GISAM',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Historial de conversaciones',
                  onPressed:
                      _requiresAccount || _historyLoading ? null : _openHistory,
                  icon: const Icon(Icons.history_rounded),
                ),
                IconButton(
                  tooltip: 'Nuevo chat',
                  onPressed: _requiresAccount || _loading
                      ? null
                      : _startNewConversation,
                  icon: const Icon(Icons.add_comment_outlined),
                ),
              ],
            ),
          ),
          if (_messages.isEmpty)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: .95),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _requiresAccount
                              ? 'Conversemos cuando estés listo'
                              : 'Hola, aquí estoy para escucharte',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _requiresAccount
                              ? 'Inicia sesión con Google para habilitar el chat '
                                  'y mantener tu experiencia protegida.'
                              : 'Puedes contarme cómo te sientes o elegir un '
                                  'tema para empezar.',
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 18),
                        if (!_requiresAccount)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              'Quiero relajarme',
                              'Necesito ordenar mis ideas',
                              '¿Cómo puedo cuidar mi ánimo?',
                            ]
                                .map(
                                  (suggestion) => ActionChip(
                                    avatar: const Icon(
                                      Icons.chat_bubble_outline,
                                      size: 17,
                                    ),
                                    label: Text(suggestion),
                                    onPressed: () {
                                      _textController.text = suggestion;
                                      _textController.selection =
                                          TextSelection.collapsed(
                                        offset: suggestion.length,
                                      );
                                    },
                                  ),
                                )
                                .toList(),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, color: colors.primary),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'GISAM ofrece acompañamiento general y no '
                              'sustituye atención profesional.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                itemCount: _messages.length,
                itemBuilder: (context, index) =>
                    _MessageBubble(message: _messages[index]),
              ),
            ),
          if (_canRate)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text('¿Te resultó útil?'),
                  IconButton(
                    tooltip: 'Sí, fue útil',
                    onPressed: () => _rate(true),
                    icon: const Icon(Icons.thumb_up_alt_outlined),
                  ),
                  IconButton(
                    tooltip: 'No fue útil',
                    onPressed: () => _rate(false),
                    icon: const Icon(Icons.thumb_down_alt_outlined),
                  ),
                ],
              ),
            ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _supportLoading ? null : _findSupport,
                icon: _supportLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.health_and_safety_outlined),
                label: Text(
                  _supportLoading ? 'Buscando zona?' : 'Encontrar ayuda',
                ),
              ),
            ),
          ),
          if (_requiresAccount)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _signingIn ? null : _signIn,
                  icon: Icon(
                    _signingIn ? Icons.hourglass_top : Icons.login_rounded,
                  ),
                  label: Text(
                    _signingIn ? 'Conectando…' : 'Iniciar sesión con Google',
                  ),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      enabled: !_loading,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Escribe tu mensaje…',
                        prefixIcon: Icon(Icons.edit_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Análisis opcional con cámara',
                    onPressed:
                        _loading || _cameraLoading ? null : _analyzeWithCamera,
                    icon: _cameraLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.camera_alt_outlined),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    tooltip: 'Enviar mensaje',
                    onPressed: _loading ? null : _send,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(52, 52),
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                    ),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  final String text;
  final bool isUser;
  final bool isError;
  final String? emotion;
  final String? model;
  final String? timing;
  final String? persistenceWarning;

  const _ChatMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
    this.emotion,
    this.model,
    this.timing,
    this.persistenceWarning,
  });
}

class _MessageBubble extends StatelessWidget {
  final _ChatMessage message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = message.isUser
        ? colors.primary
        : message.isError
            ? colors.errorContainer
            : colors.surface;
    final foreground = message.isUser
        ? colors.onPrimary
        : message.isError
            ? colors.onErrorContainer
            : colors.onSurface;

    return Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(message.isUser ? 20 : 5),
            bottomRight: Radius.circular(message.isUser ? 5 : 20),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.isUser)
              Text(message.text, style: TextStyle(color: foreground))
            else
              GisamResponse(data: message.text, color: foreground),
            if (!message.isUser && message.emotion != null) ...[
              const SizedBox(height: 9),
              Text(
                'Señal orientativa: ${message.emotion}',
                style: TextStyle(
                  color: foreground.withValues(alpha: .72),
                  fontSize: 12,
                ),
              ),
            ],
            if (!message.isUser && message.model != null) ...[
              const SizedBox(height: 7),
              Text(
                'Generado por ${message.model}',
                style: TextStyle(
                  color: foreground.withValues(alpha: .68),
                  fontSize: 11,
                ),
              ),
            ],
            if (!message.isUser && message.timing != null) ...[
              const SizedBox(height: 7),
              Text(
                message.timing!,
                style: TextStyle(
                  color: foreground.withValues(alpha: .58),
                  fontSize: 10,
                ),
              ),
            ],
            if (!message.isUser && message.persistenceWarning != null) ...[
              const SizedBox(height: 9),
              Text(
                message.persistenceWarning!,
                style: TextStyle(
                  color: foreground.withValues(alpha: .78),
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
