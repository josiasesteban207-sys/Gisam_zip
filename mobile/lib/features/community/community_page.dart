import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CommunityPage extends StatefulWidget {
  final String? accountId;

  const CommunityPage({super.key, this.accountId});
  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> {
  // Each account gets a separate local wall. Legacy unscoped posts are left
  // untouched and are never shown to another signed-in account.
  String get _storageKey {
    final account = widget.accountId?.trim();
    return 'gisam_community_posts_v2_${account == null || account.isEmpty ? 'guest' : account}';
  }

  static const _moods = [
    ('Tranquilo', '🌿'),
    ('Feliz', '🌸'),
    ('Agradecido', '☀️'),
    ('Con energía', '✨'),
    ('Necesito calma', '☁️'),
  ];
  final _controller = TextEditingController();
  final List<Map<String, dynamic>> _posts = [];
  String _mood = 'Tranquilo';
  String _filter = 'Todos';
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final items = jsonDecode(raw) as List<dynamic>;
        _posts.addAll(
            items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)));
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_posts));
  }

  Future<void> _publish() async {
    final message = _controller.text.trim();
    if (message.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      _posts.insert(0, {
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'message': message,
        'mood': _mood,
        'createdAt': DateTime.now().toIso8601String(),
        'likes': 0,
        'liked': false,
      });
      await _save();
      _controller.clear();
      if (mounted) {
        FocusScope.of(context).unfocus();
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Tu momento quedó guardado en tu jardín 🌱')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo publicar: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _like(Map<String, dynamic> post) async {
    setState(() {
      final liked = post['liked'] == true;
      post['liked'] = !liked;
      post['likes'] =
          ((post['likes'] as num?)?.toInt() ?? 0) + (liked ? -1 : 1);
    });
    await _save();
  }

  Future<void> _delete(Map<String, dynamic> post) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Quitar publicación'),
              content: const Text('¿Quieres retirar este recuerdo de tu muro?'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Conservar')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Eliminar')),
              ],
            ));
    if (ok == true) {
      setState(() => _posts.remove(post));
      await _save();
    }
  }

  String _when(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return 'Ahora';
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'Ahora';
    if (diff.inHours < 1) return 'Hace ${diff.inMinutes} min';
    if (diff.inDays < 1) return 'Hace ${diff.inHours} h';
    if (diff.inDays == 1) return 'Ayer';
    return 'Hace ${diff.inDays} días';
  }

  String _emoji(String mood) =>
      _moods.where((m) => m.$1 == mood).map((m) => m.$2).firstOrNull ?? '🌱';

  @override
  Widget build(BuildContext context) {
    final visible = _filter == 'Todos'
        ? _posts
        : _posts.where((p) => (p['mood'] ?? 'Tranquilo') == _filter).toList();
    return Material(
        color: Colors.transparent,
        child: SafeArea(
            child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
                children: [
              Container(
                height: 190,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFD9799D),
                        Color(0xFFD9799D),
                        Color(0xFFE9A9B7)
                      ]),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x18315C46),
                        blurRadius: 22,
                        offset: Offset(0, 9))
                  ],
                ),
                child: Stack(children: [
                  const Positioned(
                      right: 0,
                      top: 0,
                      child: Icon(Icons.local_florist_rounded,
                          size: 100, color: Color(0x557EA77D))),
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 6),
                            decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .16),
                                borderRadius: BorderRadius.circular(20)),
                            child: const Text('GISAM · TU MURO LOCAL',
                                style: TextStyle(
                                    fontSize: 10,
                                    letterSpacing: 1,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white))),
                        const Spacer(),
                        const Text('Este jardín\ntambién es tuyo.',
                            style: TextStyle(
                                fontSize: 26,
                                height: 1.08,
                                fontWeight: FontWeight.w900,
                                color: Colors.white)),
                        const SizedBox(height: 7),
                        const Text(
                            'Un espacio personal para expresarte y crecer.',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xFFEAF1E5))),
                      ]),
                ]),
              ),
              const SizedBox(height: 18),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Expanded(
                    child: Text('¿Cómo está tu corazón hoy?',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFD9799D)))),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                      color: const Color(0xFFEAF1E5),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text('${_posts.length} momentos',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF52745A))),
                ),
              ]),
              const SizedBox(height: 10),
              Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: _moods
                      .map((m) => ChoiceChip(
                            selected: _mood == m.$1,
                            label: Text('${m.$2} ${m.$1}'),
                            onSelected: (_) => setState(() => _mood = m.$1),
                            selectedColor: const Color(0xFFDCEBDD),
                            backgroundColor: const Color(0xFFFFF9F1),
                            side: BorderSide(
                                color: _mood == m.$1
                                    ? const Color(0xFFE9A9B7)
                                    : const Color(0xFFE8E2D8)),
                          ))
                      .toList()),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: const Color(0xFFFFFCF8),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: const Color(0xFFE3EAE0)),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x12315C46),
                          blurRadius: 20,
                          offset: Offset(0, 7))
                    ]),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        CircleAvatar(
                            backgroundColor: const Color(0xFFEAF1E5),
                            child: Text(_emoji(_mood),
                                style: const TextStyle(fontSize: 20))),
                        const SizedBox(width: 9),
                        Expanded(
                            child: Text('Un pensamiento ${_mood.toLowerCase()}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFD9799D)))),
                      ]),
                      const SizedBox(height: 12),
                      TextField(
                          controller: _controller,
                          minLines: 3,
                          maxLines: 5,
                          maxLength: 500,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                              labelText: 'Tu momento',
                              hintText: 'Escribe algo que quieras recordar…',
                              filled: true,
                              fillColor: const Color(0xFFF2F6EF),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none),
                              counterStyle: const TextStyle(fontSize: 10))),
                      SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _saving ? null : _publish,
                            icon: _saving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))
                                : const Icon(Icons.spa_rounded),
                            label: Text(
                                _saving ? 'Guardando…' : 'Guardar mi momento'),
                            style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFD9799D),
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13)),
                          )),
                    ]),
              ),
              const SizedBox(height: 24),
              const Text('El jardín de momentos',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF315C46))),
              const SizedBox(height: 9),
              SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                      children: ['Todos', ..._moods.map((m) => m.$1)]
                          .map((f) => Padding(
                                padding: const EdgeInsets.only(right: 7),
                                child: ChoiceChip(
                                    label: Text(f == 'Todos'
                                        ? '🌼 Todos'
                                        : '${_emoji(f)} $f'),
                                    selected: _filter == f,
                                    onSelected: (_) =>
                                        setState(() => _filter = f),
                                    selectedColor: const Color(0xFFDCEBDD)),
                              ))
                          .toList())),
              const SizedBox(height: 12),
              if (_loading)
                const Center(
                    child: Padding(
                        padding: EdgeInsets.all(28),
                        child: CircularProgressIndicator()))
              else if (visible.isEmpty)
                Container(
                    padding: const EdgeInsets.all(26),
                    decoration: BoxDecoration(
                        color: const Color(0xFFFFF9F1),
                        borderRadius: BorderRadius.circular(22)),
                    child: Column(children: [
                      const Text('🌱', style: TextStyle(fontSize: 42)),
                      const SizedBox(height: 8),
                      Text(
                          _posts.isEmpty
                              ? 'Aquí comienza algo bonito'
                              : 'Aún no hay momentos de este ánimo',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFD9799D))),
                      const SizedBox(height: 4),
                      const Text('Cada palabra es una semilla.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF7C887B))),
                    ]))
              else
                ...visible.map((post) {
                  final mood = post['mood']?.toString() ?? 'Tranquilo';
                  final liked = post['liked'] == true;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 11),
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFCF8),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE7EBDD)),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x0D315C46),
                            blurRadius: 16,
                            offset: Offset(0, 5))
                      ],
                    ),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            CircleAvatar(
                                radius: 19,
                                backgroundColor: const Color(0xFFF7E7E9),
                                child: Text(_emoji(mood),
                                    style: const TextStyle(fontSize: 19))),
                            const SizedBox(width: 9),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  const Text('Mi jardín',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFD9799D))),
                                  Text(
                                      '${_when(post['createdAt'])} · ${mood.toLowerCase()}',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF8A9188))),
                                ])),
                            IconButton(
                                tooltip: 'Eliminar',
                                onPressed: () => _delete(post),
                                icon: const Icon(Icons.more_horiz_rounded,
                                    color: Color(0xFF899487))),
                          ]),
                          const SizedBox(height: 10),
                          Text(post['message']?.toString() ?? '',
                              style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.45,
                                  color: Color(0xFF315C46))),
                          const Divider(height: 22, color: Color(0xFFF0ECE5)),
                          Row(children: [
                            Semantics(
                              button: true,
                              label: liked ? 'Quitar me gusta' : 'Me gusta',
                              value:
                                  '${(post['likes'] as num?)?.toInt() ?? 0} me gusta',
                              child: InkWell(
                                  onTap: () => _like(post),
                                  borderRadius: BorderRadius.circular(18),
                                  child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 5),
                                      child: Row(children: [
                                        Icon(
                                            liked
                                                ? Icons.favorite_rounded
                                                : Icons.favorite_border_rounded,
                                            size: 19,
                                            color: liked
                                                ? const Color(0xFFE58DA2)
                                                : const Color(0xFF829080)),
                                        const SizedBox(width: 6),
                                        Text(
                                            '${(post['likes'] as num?)?.toInt() ?? 0}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF718071))),
                                      ]))),
                            ),
                            const Spacer(),
                            const Text('Un paso a la vez 🌷',
                                style: TextStyle(
                                    fontSize: 11, color: Color(0xFF9A9F91))),
                          ]),
                        ]),
                  );
                }),
              const SizedBox(height: 8),
              const Text(
                  'Este muro muestra solo las publicaciones guardadas para esta cuenta en este dispositivo. No se comparte ni se sincroniza.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11, color: Color(0xFF92988D), height: 1.4)),
            ])));
  }
}
