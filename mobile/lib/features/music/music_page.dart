import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/gisam_asset_icon.dart';
import '../../core/gisam_controller.dart';
import '../../core/services/spotify_service.dart';

class MusicPage extends StatefulWidget {
  final GisamController controller;
  final String? accountId;

  const MusicPage({
    super.key,
    required this.controller,
    required this.accountId,
  });

  @override
  State<MusicPage> createState() => _MusicPageState();
}

class _MusicPageState extends State<MusicPage> {
  static const _sessions = [
    ('Respirar y pausar', '5 min · una pausa consciente', 5),
    ('Concentración suave', '15 min · un momento para enfocarte', 15),
    ('Descanso nocturno', '20 min · baja el ritmo antes de dormir', 20),
  ];

  final _spotify = SpotifyService();
  final _playlistSearch = TextEditingController();
  Timer? _timer;
  int _selected = 0;
  int _remainingSeconds = 5 * 60;
  bool _playing = false;
  bool _missionRecorded = false;
  bool _spotifyLoading = false;
  bool _spotifyConnected = false;
  List<SpotifyPlaylist> _playlists = [];
  String? _spotifyError;

  int get _selectedDuration => _sessions[_selected].$3 * 60;

  @override
  void dispose() {
    _timer?.cancel();
    _playlistSearch.dispose();
    _spotify.disconnect();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MusicPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accountId != widget.accountId) {
      _timer?.cancel();
      _playing = false;
      _remainingSeconds = _selectedDuration;
      _spotify.disconnect();
      _playlists = [];
      _playlistSearch.clear();
      _spotifyConnected = false;
      _spotifyError = null;
    }
  }

  void _toggleSession() {
    if (_playing) {
      setState(() => _playing = false);
      _timer?.cancel();
      return;
    }

    if (_remainingSeconds == 0) {
      _remainingSeconds = _selectedDuration;
    }
    setState(() => _playing = true);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_playing) return;
      if (_remainingSeconds <= 1) {
        _timer?.cancel();
        setState(() {
          _remainingSeconds = 0;
          _playing = false;
        });
        unawaited(_recordCompletedSession());
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  Future<void> _recordCompletedSession() async {
    if (_missionRecorded) return;
    try {
      await widget.controller.completeMission('music');
      _missionRecorded = true;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Sesión completada · misión registrada.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se registró la misión: $error')),
        );
      }
    }
  }

  Future<void> _connectSpotify() async {
    setState(() {
      _spotifyLoading = true;
      _spotifyError = null;
    });
    try {
      await _spotify.connect();
      final playlists = await _spotify.loadMyPlaylists();
      if (mounted) {
        setState(() {
          _playlists = playlists;
          _spotifyConnected = true;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _spotifyError = error.toString());
    } finally {
      if (mounted) setState(() => _spotifyLoading = false);
    }
  }

  Future<void> _openPlaylist(SpotifyPlaylist playlist) async {
    try {
      await _spotify.openPlaylist(playlist);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo abrir Spotify: $error')),
        );
      }
    }
  }

  String get _remainingLabel {
    final minutes = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final query = _playlistSearch.text.trim().toLowerCase();
    final playlists = _playlists
        .where((p) => p.name.toLowerCase().contains(query))
        .toList(growable: false);
    final progress = (1 - (_remainingSeconds / _selectedDuration))
        .clamp(0.0, 1.0)
        .toDouble();
    final session = _sessions[_selected];

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
        children: [
          Row(children: [
            const Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('GISAM  /  MOMENTO PARA TI',
                    style: TextStyle(
                        color: Color(0xFF829783),
                        fontSize: 10,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 5),
                Text('Música y calma',
                    style: TextStyle(
                        color: Color(0xFF315C46),
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -.8)),
              ],
            )),
            Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                    color: const Color(0xFFE7F0E3),
                    borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.spa_rounded,
                    color: Color(0xFF527A5B), size: 25)),
          ]),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(21),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF315C46),
                    Color(0xFF477657),
                    Color(0xFF83A982)
                  ]),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x26315C46),
                    blurRadius: 22,
                    offset: Offset(0, 10))
              ],
            ),
            child: Stack(children: [
              Positioned(
                  right: -8,
                  top: 0,
                  child: Icon(Icons.graphic_eq_rounded,
                      size: 112, color: Colors.white.withValues(alpha: .13))),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(30)),
                    child: const Text('TU JARDÍN SONORO',
                        style: TextStyle(
                            color: Color(0xFFEAF4E8),
                            fontSize: 10,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w900))),
                const SizedBox(height: 20),
                const Text('Baja el ruido.\nVuelve a ti.',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 29,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -.7)),
                const SizedBox(height: 9),
                const Text(
                    'Un espacio para respirar, concentrarte y disfrutar tu propio ritmo.',
                    style: TextStyle(
                        color: Color(0xFFE5F0E2), height: 1.4, fontSize: 12)),
                const SizedBox(height: 18),
                const Row(children: [
                  Icon(Icons.headphones_rounded,
                      color: Color(0xFFD7E9D2), size: 17),
                  SizedBox(width: 7),
                  Text('Tu música acompaña tu momento',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                ]),
              ]),
            ]),
          ),
          const SizedBox(height: 24),
          Row(children: [
            const Expanded(
                child: Text('Conecta con tu música',
                    style: TextStyle(
                        color: Color(0xFF315C46),
                        fontSize: 19,
                        fontWeight: FontWeight.w900))),
            _tag(
                _spotifyConnected ? 'CONECTADO' : 'SPOTIFY',
                _spotifyConnected
                    ? const Color(0xFFE1F0E1)
                    : const Color(0xFFF0F2EB)),
          ]),
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
                color: const Color(0xFFFFFEFA),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: const Color(0xFFE5EDE0)),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x0D315C46),
                      blurRadius: 16,
                      offset: Offset(0, 6))
                ]),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                        color: const Color(0xFFE8F2E5),
                        borderRadius: BorderRadius.circular(16)),
                    child: const Center(
                        child: GisamAssetIcon(
                            assetPath: 'assets/themes/musica/Spotify.jpg',
                            size: 34,
                            borderRadius: 9))),
                const SizedBox(width: 12),
                const Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Tu biblioteca',
                          style: TextStyle(
                              color: Color(0xFF315C46),
                              fontSize: 15,
                              fontWeight: FontWeight.w900)),
                      SizedBox(height: 3),
                      Text('Tus playlists, a un toque',
                          style: TextStyle(
                              color: Color(0xFF829084), fontSize: 11)),
                    ])),
                if (_spotifyLoading)
                  const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5))
                else
                  FilledButton(
                      onPressed: _connectSpotify,
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFD9799D),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14))),
                      child: Text(_spotifyConnected ? 'Actualizar' : 'Conectar',
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800))),
              ]),
              const SizedBox(height: 13),
              Text(
                  widget.accountId == null
                      ? 'Conecta tu cuenta personal para explorar y abrir tus playlists.'
                      : 'Tu cuenta GISAM está activa. Spotify utilizará tu propia sesión.',
                  style: const TextStyle(
                      color: Color(0xFF78877B), fontSize: 12, height: 1.4)),
              if (!_spotify.isConfigured && !_spotifyConnected)
                const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                        'Spotify aún no está configurado en esta compilación. La pausa guiada sigue disponible.',
                        style: TextStyle(
                            color: Color(0xFF9A7952),
                            fontSize: 11,
                            height: 1.35))),
              if (_spotifyError != null)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_spotifyError!,
                        style: const TextStyle(
                            color: Color(0xFFB64B45), fontSize: 11))),
              if (_playlists.isNotEmpty) ...[
                const SizedBox(height: 15),
                TextField(
                    controller: _playlistSearch,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                        hintText: 'Buscar una playlist...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _playlistSearch.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.close_rounded)),
                        filled: true,
                        fillColor: const Color(0xFFF4F7F1),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 12),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none))),
                const SizedBox(height: 12),
                Row(children: [
                  const Expanded(
                      child: Text('TUS PLAYLISTS',
                          style: TextStyle(
                              color: Color(0xFF829084),
                              fontSize: 10,
                              letterSpacing: 1.1,
                              fontWeight: FontWeight.w900))),
                  Text('${playlists.length} resultados',
                      style: const TextStyle(
                          color: Color(0xFF829084), fontSize: 10)),
                ]),
                const SizedBox(height: 7),
                if (playlists.isEmpty)
                  const Text('No encontramos coincidencias.',
                      style: TextStyle(color: Color(0xFF829084))),
                ...playlists.map((p) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 2),
                    leading: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: p.imageUrl == null
                            ? Container(
                                width: 46,
                                height: 46,
                                color: const Color(0xFFE8F0E5),
                                child: const Icon(Icons.queue_music_rounded,
                                    color: Color(0xFF527A5B)))
                            : Image.network(p.imageUrl!,
                                width: 46,
                                height: 46,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.queue_music_rounded))),
                    title: Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Color(0xFFD9799D),
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                    trailing: const Icon(Icons.open_in_new_rounded,
                        size: 17, color: Color(0xFF6E8A70)),
                    onTap: () => _openPlaylist(p))),
              ] else if (_spotifyConnected)
                const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('No encontramos playlists en esta cuenta.',
                        style:
                            TextStyle(color: Color(0xFF829084), fontSize: 12))),
            ]),
          ),
          const SizedBox(height: 25),
          const Text('Tu pausa consciente',
              style: TextStyle(
                  color: Color(0xFF315C46),
                  fontSize: 19,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          const Text('Regálate unos minutos sin prisa.',
              style: TextStyle(color: Color(0xFF829084), fontSize: 12)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 21, 18, 18),
            decoration: BoxDecoration(
                color: const Color(0xFFFFFEFA),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFE5EDE0)),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x0D315C46),
                      blurRadius: 16,
                      offset: Offset(0, 6))
                ]),
            child: Column(children: [
              SizedBox(
                  width: 174,
                  height: 174,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                        child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 9,
                            strokeCap: StrokeCap.round,
                            backgroundColor: const Color(0xFFEAF0E6),
                            valueColor: const AlwaysStoppedAnimation(
                                Color(0xFF6F9B72)))),
                    Container(
                        width: 144,
                        height: 144,
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(colors: [
                              Color(0xFFF0F6EC),
                              Color(0xFFDDEBD7)
                            ])),
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                  _playing
                                      ? Icons.self_improvement_rounded
                                      : Icons.spa_rounded,
                                  color: const Color(0xFF527A5B),
                                  size: 27),
                              const SizedBox(height: 5),
                              Text(_remainingLabel,
                                  style: const TextStyle(
                                      color: Color(0xFFD9799D),
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -1)),
                              Text(_playing ? 'EN CURSO' : 'TIEMPO PARA TI',
                                  style: const TextStyle(
                                      color: Color(0xFF819381),
                                      fontSize: 8,
                                      letterSpacing: 1,
                                      fontWeight: FontWeight.w900)),
                            ])),
                  ])),
              const SizedBox(height: 17),
              Text(session.$1,
                  style: const TextStyle(
                      color: Color(0xFFD9799D),
                      fontSize: 17,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(session.$2,
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(color: Color(0xFF829084), fontSize: 11)),
              const SizedBox(height: 17),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                      onPressed: _toggleSession,
                      icon: Icon(_playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                      label:
                          Text(_playing ? 'Pausar sesión' : 'Comenzar pausa'),
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFD9799D),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16))))),
              const SizedBox(height: 9),
              const Text(
                  'El temporizador acompaña tu pausa; no reproduce audio por sí solo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Color(0xFF91A092), fontSize: 10, height: 1.4)),
            ]),
          ),
          const SizedBox(height: 24),
          const Text('Elige tu ambiente',
              style: TextStyle(
                  color: Color(0xFF315C46),
                  fontSize: 19,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          const Text('Cada momento tiene su propio ritmo.',
              style: TextStyle(color: Color(0xFF829084), fontSize: 12)),
          const SizedBox(height: 12),
          ...List.generate(_sessions.length, (index) {
            final item = _sessions[index];
            final selected = index == _selected;
            final icon = index == 0
                ? Icons.air_rounded
                : index == 1
                    ? Icons.auto_awesome_rounded
                    : Icons.nightlight_round;
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Material(
                color: selected
                    ? const Color(0xFFEAF2E6)
                    : const Color(0xFFFFFEFA),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _playing
                      ? null
                      : () => setState(() {
                            _selected = index;
                            _remainingSeconds = item.$3 * 60;
                          }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 13),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: selected
                                ? const Color(0xFF9DBB9A)
                                : const Color(0xFFE7EDE4),
                            width: selected ? 1.4 : 1)),
                    child: Row(children: [
                      Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(15),
                              gradient: LinearGradient(
                                  colors: selected
                                      ? const [
                                          Color(0xFFD9799D),
                                          Color(0xFFE9A9B7)
                                        ]
                                      : const [
                                          Color(0xFFF1F4EC),
                                          Color(0xFFE7EDE2)
                                        ])),
                          child: Icon(icon,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF52745B))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(item.$1,
                                style: const TextStyle(
                                    color: Color(0xFFD9799D),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900)),
                            const SizedBox(height: 3),
                            Text(item.$2,
                                style: const TextStyle(
                                    color: Color(0xFF829084), fontSize: 10)),
                          ])),
                      _tag(
                          '${item.$3} min',
                          selected
                              ? const Color(0xFFD4E5D0)
                              : const Color(0xFFF3F5EF)),
                      if (selected) ...[
                        const SizedBox(width: 7),
                        const Icon(Icons.check_circle_rounded,
                            color: Color(0xFF527A5B), size: 18),
                      ],
                    ]),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _tag(String label, Color background) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
            color: background, borderRadius: BorderRadius.circular(20)),
        child: Text(label,
            style: const TextStyle(
                color: Color(0xFF52745B),
                fontSize: 9,
                fontWeight: FontWeight.w900,
                letterSpacing: .5)),
      );
}
