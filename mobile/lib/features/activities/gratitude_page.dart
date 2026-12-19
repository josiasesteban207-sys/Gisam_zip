import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/gisam_controller.dart';
import '../../core/services/diary_vault_service.dart';
import 'gratitude_record.dart';

class GratitudePage extends StatefulWidget {
  final GisamController controller;
  final Future<void> Function()? onSaved;
  const GratitudePage({super.key, required this.controller, this.onSaved});

  @override
  State<GratitudePage> createState() => _GratitudePageState();
}

class _SavedGratitude {
  final GratitudeRecord record;
  const _SavedGratitude(this.record);
}

class _GratitudePageState extends State<GratitudePage>
    with WidgetsBindingObserver {
  static const _forest = Color(0xFF315C46);
  static const _leaf = Color(0xFF8BA88E);
  static const _cream = Color(0xFFFFF8F2);

  final _moment = TextEditingController();
  final _feeling = TextEditingController();
  final _learning = TextEditingController();

  DiaryVaultService? _vault;
  List<_SavedGratitude> _records = [];
  DateTime _selectedDate = DateTime.now();
  String? _mood;
  final Set<String> _standout = {};
  final Set<String> _thankfulFor = {};
  bool _loading = true;
  bool _saving = false;
  bool _unlocked = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prepareVault();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _vault?.lock();
      if (mounted) {
        setState(() {
          _unlocked = false;
          _records = [];
          _message = 'El diario se bloqueó al salir de la aplicación.';
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vault?.lock();
    _moment.dispose();
    _feeling.dispose();
    _learning.dispose();
    super.dispose();
  }

  Future<void> _prepareVault() async {
    if (mounted) setState(() => _loading = true);
    final userId = widget.controller.userId;
    if (userId.isEmpty || userId == 'usuario_demo') {
      if (mounted) {
        setState(() {
          _loading = false;
          _unlocked = false;
          _message =
              'Inicia sesión para guardar tus agradecimientos de forma privada.';
        });
      }
      return;
    }

    final vault = DiaryVaultService(
      api: widget.controller.api,
      userId: userId,
    );
    try {
      final configured = await vault.hasCloudKeyring();
      final alreadyUnlocked = await vault.isUnlocked();
      if (!mounted) {
        await vault.lock();
        return;
      }
      if (!alreadyUnlocked) {
        final passphrase = TextEditingController();
        final confirmation = TextEditingController();
        final accepted = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: _cream,
            title:
                Text(configured ? 'Desbloquear diario' : 'Proteger tu diario'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(configured
                      ? 'Usa tu frase privada para abrir tus registros de gratitud.'
                      : 'Crea una frase privada de al menos 12 caracteres. Será la llave de tu diario cifrado.'),
                  const SizedBox(height: 14),
                  TextField(
                    controller: passphrase,
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Frase privada',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (!configured) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmation,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Repite la frase',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'GISAM no puede recuperar esta frase. Guárdala en un lugar seguro.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8B5D5D)),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(configured ? 'Desbloquear' : 'Crear diario'),
              ),
            ],
          ),
        );

        if (!mounted || accepted != true) {
          passphrase.dispose();
          confirmation.dispose();
          if (mounted) {
            setState(() {
              _loading = false;
              _unlocked = false;
              _message = 'Tu diario permanece bloqueado.';
            });
          }
          return;
        }
        try {
          if (configured) {
            await vault.unlock(passphrase.text);
          } else {
            if (passphrase.text != confirmation.text) {
              throw ArgumentError('Las frases no coinciden.');
            }
            await vault.setup(passphrase.text);
          }
        } finally {
          passphrase.dispose();
          confirmation.dispose();
        }
      }

      final entries = await vault.loadEntries();
      final parsed = <_SavedGratitude>[];
      for (final entry in entries) {
        final record = GratitudeRecord.tryParse(entry.text);
        if (record != null) parsed.add(_SavedGratitude(record));
      }
      parsed.sort((a, b) => b.record.dayKey.compareTo(a.record.dayKey));
      if (!mounted) {
        await vault.lock();
        return;
      }
      setState(() {
        _vault = vault;
        _records = parsed;
        _loading = false;
        _unlocked = true;
        _message = null;
      });
    } catch (error) {
      await vault.lock();
      if (mounted) {
        setState(() {
          _loading = false;
          _unlocked = false;
          _message = 'No se pudo abrir el diario: $error';
        });
      }
    }
  }

  Future<void> _save() async {
    if (_saving || !_unlocked || _vault == null) return;
    final moment = _moment.text.trim();
    final feeling = _feeling.text.trim();
    final learning = _learning.text.trim();
    if (_mood == null) {
      _showMessage('Elige cómo te sentiste hoy.');
      return;
    }
    if (moment.isEmpty && feeling.isEmpty && learning.isEmpty) {
      _showMessage('Escribe al menos una reflexión antes de guardar.');
      return;
    }

    setState(() => _saving = true);
    try {
      final record = GratitudeRecord.create(
        date: _selectedDate,
        moment: moment,
        feeling: feeling,
        learning: learning,
        mood: _mood!,
        standout: _standout.toList(),
        thankfulFor: _thankfulFor.toList(),
      );
      await _vault!.save(record.toEncryptedPayload());
      final entries = await _vault!.loadEntries();
      final parsed = <_SavedGratitude>[];
      for (final entry in entries) {
        final saved = GratitudeRecord.tryParse(entry.text);
        if (saved != null) parsed.add(_SavedGratitude(saved));
      }
      parsed.sort((a, b) => b.record.dayKey.compareTo(a.record.dayKey));
      if (!mounted) return;
      setState(() {
        _records = parsed;
        _moment.clear();
        _feeling.clear();
        _learning.clear();
        _mood = null;
        _standout.clear();
        _thankfulFor.clear();
        _saving = false;
      });
      if (widget.onSaved != null) {
        await widget.onSaved!();
      } else {
        try {
          if (widget.controller.missions.any(
              (mission) => mission.id == 'gratitude' && !mission.completed)) {
            await widget.controller.completeMission('gratitude');
          }
        } catch (_) {
          // A mission reward must not affect saving the private entry.
        }
      }
      _showMessage('Tu informe diario quedó guardado en el diario cifrado.');
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        _showMessage('No se pudo guardar: $error');
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(DateTime.now())
          ? DateTime.now()
          : _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  List<_SavedGratitude> get _selectedRecords {
    final key = GratitudeRecord.dateKey(_selectedDate);
    return _records.where((item) => item.record.dayKey == key).toList();
  }

  GratitudeWeeklyStats get _weeklyStats =>
      GratitudeWeeklyStats.fromRecords(_records.map((item) => item.record));

  Future<void> _showReport(GratitudeRecord record) async {
    final report = record.buildReport();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cream,
        title: const Text(
          'Informe diario',
          style: TextStyle(color: _forest, fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            report,
            style: const TextStyle(color: _forest, height: 1.5),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: report));
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              _showMessage('Informe copiado.');
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copiar informe'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: _forest, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(subtitle,
                style: const TextStyle(color: Color(0xFF827A68), fontSize: 11)),
          ],
        ),
      );

  Widget _emotionTrafficLight() {
    final options = [
      {
        'color': const Color(0xFFD95B5B),
        'soft': const Color(0xFFFFE8E5),
        'label': 'Rojo',
        'mood': '😭',
        'title': 'Necesito detenerme',
        'description': 'Me siento muy mal o sobrepasado. Puedo hacer una pausa y buscar compañía de confianza.',
        'action': 'Respira con calma y cuéntale a alguien de confianza cómo te encuentras.',
      },
      {
        'color': const Color(0xFFE5AE45),
        'soft': const Color(0xFFFFF3D8),
        'label': 'Amarillo',
        'mood': '😢',
        'title': 'Necesito revisar cómo estoy',
        'description': 'Me siento inquieto, confundido o con emociones mezcladas.',
        'action': 'Identifica qué necesitas y elige algo tranquilo que te ayude.',
      },
      {
        'color': const Color(0xFF5A9B69),
        'soft': const Color(0xFFE7F3E7),
        'label': 'Verde',
        'mood': '😊',
        'title': 'Me siento bien',
        'description': 'Me siento tranquilo o con energía para continuar.',
        'action': 'Disfruta el momento y comparte esa alegría si te apetece.',
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Semáforo emocional',
          'No hay emociones incorrectas. Identifica cómo estás ahora.',
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFCF8),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFDCE7D8)),
          ),
          child: Column(
            children: [
              for (final option in options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: option['soft'] as Color,
                    borderRadius: BorderRadius.circular(15),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => setState(
                        () => _mood = option['mood'] as String,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(11),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 13,
                              height: 42,
                              decoration: BoxDecoration(
                                color: option['color'] as Color,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    option['label'] as String,
                                    style: TextStyle(
                                      color: option['color'] as Color,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    option['title'] as String,
                                    style: const TextStyle(
                                      color: _forest,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    option['description'] as String,
                                    style: const TextStyle(
                                      color: Color(0xFF6F746B),
                                      fontSize: 11,
                                      height: 1.3,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    option['action'] as String,
                                    style: const TextStyle(
                                      color: _forest,
                                      fontSize: 11,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (_mood == option['mood'])
                              Icon(Icons.check_circle_rounded,
                                  color: option['color'] as Color, size: 20)
                            else
                              Icon(Icons.circle_outlined,
                                  color: option['color'] as Color, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 2),
              const Text(
                'Tu estado puede cambiar. Puedes volver a elegir cuando quieras.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF827A68), fontSize: 10),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reflectionField({
    required TextEditingController controller,
    required String label,
    required String hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFCF8),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDCE7D8)),
        ),
        child: TextField(
          controller: controller,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            counterText: '',
            filled: false,
            contentPadding: const EdgeInsets.fromLTRB(2, 9, 2, 10),
            border: InputBorder.none,
          ),
        ),
      ),
    );
  }

  Widget _multiSelect({
    required String title,
    required List<String> options,
    required Set<String> selected,
    required ValueChanged<String> onToggle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                color: _forest, fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 7),
        Wrap(
          spacing: 7,
          runSpacing: 5,
          children: options.map((option) {
            final active = selected.contains(option);
            return FilterChip(
              label: Text(option),
              selected: active,
              onSelected: (_) => onToggle(option),
              selectedColor: const Color(0xFFC8DEC5),
              backgroundColor: Colors.white,
              checkmarkColor: _forest,
              labelStyle: const TextStyle(color: _forest, fontSize: 11),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _weeklyPanel() {
    final stats = _weeklyStats;
    final topThankful = stats.thankfulCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topStandout = stats.standoutCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1E5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tu semana en gratitud',
              style: TextStyle(
                  color: _forest, fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _stat(stats.entries.toString(), 'Registros')),
              const SizedBox(width: 8),
              Expanded(
                  child: _stat(stats.activeDays.toString(), 'Días activos')),
              const SizedBox(width: 8),
              Expanded(
                  child: _stat(
                      (stats.happy + stats.sad + stats.verySad).toString(),
                      'Emociones')),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Estado registrado: 😊 ${stats.happy}   😢 ${stats.sad}   😭 ${stats.verySad}',
            style: const TextStyle(color: _forest, fontSize: 12),
          ),
          if (topStandout.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
                'En lo que más te destacaste: ${topStandout.first.key} (${topStandout.first.value})',
                style: const TextStyle(color: _forest, fontSize: 12)),
          ],
          if (topThankful.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
                'Lo que más agradeciste: ${topThankful.first.key} (${topThankful.first.value})',
                style: const TextStyle(color: _forest, fontSize: 12)),
          ],
          if (stats.entries == 0)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Aquí aparecerán tus registros reales de esta semana.',
                style: TextStyle(color: Color(0xFF788274), fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    color: _forest, fontSize: 20, fontWeight: FontWeight.w900)),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _leaf, fontSize: 10)),
          ],
        ),
      );

  Widget _reportCard(_SavedGratitude item) {
    final record = item.record;
    final preview = record.moment.isNotEmpty
        ? record.moment
        : record.feeling.isNotEmpty
            ? record.feeling
            : record.learning;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Text(record.mood, style: const TextStyle(fontSize: 25)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(record.dayKey,
                    style: const TextStyle(
                        color: _forest, fontWeight: FontWeight.w800)),
                Text(
                  preview.isEmpty ? 'Informe de gratitud' : preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(color: Color(0xFF827A68), fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Consultar informe',
            onPressed: () => _showReport(record),
            icon: const Icon(Icons.description_outlined, color: _leaf),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        foregroundColor: _forest,
        elevation: 0,
        title: const Text('Gratitud diaria',
            style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_unlocked
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline_rounded,
                            color: _leaf, size: 44),
                        const SizedBox(height: 12),
                        Text(
                          _message ?? 'Tu diario está bloqueado.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _forest),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _prepareVault,
                          icon: const Icon(Icons.lock_open_rounded),
                          label: const Text('Desbloquear diario'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF315C46), Color(0xFF477A62)],
                        ),
                        borderRadius: BorderRadius.circular(23),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('CULTIVA LO BUENO',
                                    style: TextStyle(
                                        color: Color(0xFFDCE8D8),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.1)),
                                SizedBox(height: 8),
                                Text(
                                    'Un día, tres reflexiones y motivos para agradecer.',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900)),
                                SizedBox(height: 6),
                                Text(
                                    'Tus respuestas se cifran antes de sincronizarse.',
                                    style: TextStyle(
                                        color: Color(0xFFE7EEE3), fontSize: 11)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            width: 66,
                            height: 76,
                            decoration: BoxDecoration(
                              color: Color(0x33FFFFFF),
                              borderRadius: BorderRadius.all(Radius.circular(22)),
                              border: Border.all(color: Color(0x55FFFFFF)),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.wb_sunny_rounded,
                                    color: Color(0xFFF2D99A), size: 19),
                                SizedBox(height: 2),
                                Icon(Icons.spa_rounded,
                                    color: Color(0xFFE1EBD8), size: 34),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _weeklyPanel(),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Tu registro',
                              style: TextStyle(
                                  color: _forest,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900)),
                        ),
                        TextButton.icon(
                          onPressed: _chooseDate,
                          icon: const Icon(Icons.calendar_month_rounded),
                          label: Text(
                            '${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}',
                          ),
                        ),
                      ],
                    ),
                    _emotionTrafficLight(),
                    const SizedBox(height: 14),
                    _reflectionField(
                      controller: _moment,
                      label: '¿Qué momento quiero recordar?',
                      hint: 'Describe algo que haya marcado tu día...',
                    ),
                    _reflectionField(
                      controller: _feeling,
                      label: '¿Cómo me sentí y por qué?',
                      hint: 'Pon en palabras cómo viviste ese momento...',
                    ),
                    _reflectionField(
                      controller: _learning,
                      label: '¿Qué aprendí o descubrí hoy?',
                      hint: 'Una idea, un avance o algo que notaste...',
                    ),
                    const SizedBox(height: 5),
                    _multiSelect(
                      title: '¿En qué me destaqué?',
                      options: GratitudeRecord.standoutOptions,
                      selected: _standout,
                      onToggle: (value) => setState(() {
                        if (!_standout.add(value)) _standout.remove(value);
                      }),
                    ),
                    const SizedBox(height: 15),
                    _multiSelect(
                      title: '¿Qué más agradezco?',
                      options: GratitudeRecord.thankfulOptions,
                      selected: _thankfulFor,
                      onToggle: (value) => setState(() {
                        if (!_thankfulFor.add(value)) {
                          _thankfulFor.remove(value);
                        }
                      }),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: _forest,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.lock_rounded),
                        label: Text(_saving
                            ? 'Guardando informe...'
                            : 'Guardar mi día'),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Informes del día (${_selectedRecords.length} registro(s))',
                      style: const TextStyle(
                          color: _forest,
                          fontSize: 16,
                          fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 9),
                    if (_selectedRecords.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF1E5),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Text(
                          'Todavía no hay informes guardados para este día. Cuando guardes uno, podrás consultarlo aquí.',
                          style: TextStyle(color: _forest, fontSize: 12),
                        ),
                      )
                    else
                      ..._selectedRecords.map(_reportCard),
                    const SizedBox(height: 18),
                    const Text('Historial de informes',
                        style: TextStyle(
                            color: _forest,
                            fontSize: 16,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 9),
                    if (_records.isEmpty)
                      const Text(
                          'Tu historial aparecerá aquí después del primer registro.',
                          style:
                              TextStyle(color: Color(0xFF827A68), fontSize: 12))
                    else
                      ..._records
                          .where((item) =>
                              item.record.dayKey !=
                              GratitudeRecord.dateKey(_selectedDate))
                          .map(_reportCard),
                    const SizedBox(height: 10),
                    const Text(
                      'Los registros antiguos de este dispositivo se conservan sin modificarse. Los nuevos informes se cifran y se sincronizan con tu diario privado.',
                      style: TextStyle(color: Color(0xFF938A78), fontSize: 10),
                    ),
                  ],
                ),
    );
  }

  Widget _moodChip(String emoji, String label) {
    final selected = _mood == emoji;
    return ChoiceChip(
      avatar: Text(emoji, style: const TextStyle(fontSize: 18)),
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _mood = emoji),
      selectedColor: const Color(0xFFC8DEC5),
      backgroundColor: Colors.white,
      labelStyle: const TextStyle(color: _forest, fontWeight: FontWeight.w700),
    );
  }
}
