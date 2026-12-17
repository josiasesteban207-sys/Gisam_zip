import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/gisam_controller.dart';
import '../../core/services/diary_vault_service.dart';
import 'gratitude_page.dart';

class ActivitiesPage extends StatefulWidget {
  final GisamController controller;
  const ActivitiesPage({super.key, required this.controller});
  @override
  State<ActivitiesPage> createState() => _ActivitiesPageState();
}

class _ActivitiesPageState extends State<ActivitiesPage>
    with WidgetsBindingObserver {
  final _diary = TextEditingController();
  Timer? _timer;
  int _seconds = 60;
  bool _running = false;
  String _phase = 'Inhala';
  String? _message;
  DiaryVaultService? _activeDiaryVault;
  bool _diarySheetOpen = false;
  DateTime _selectedDiaryDate = DateTime.now();
  int _waterCount = 0;
  int _waterGoal = 6;
  bool _waterLoading = true;

  String get _waterDateKey {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String get _waterStorageKey => 'gisam_${widget.controller.userId}_water';
  String get _waterDateStorageKey =>
      'gisam_${widget.controller.userId}_water_date';
  String get _waterGoalStorageKey =>
      'gisam_${widget.controller.userId}_water_goal';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadWaterProgress();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _diary.clear();
      _activeDiaryVault?.lock();
      if (_diarySheetOpen && mounted) {
        Navigator.of(context, rootNavigator: true).maybePop();
        _diarySheetOpen = false;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activeDiaryVault?.lock();
    _timer?.cancel();
    _diary.dispose();
    super.dispose();
  }

  Future<void> _loadWaterProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final savedDate = prefs.getString(_waterDateStorageKey);
    final today = _waterDateKey;
    if (!mounted) return;
    setState(() {
      _waterCount =
          savedDate == today ? (prefs.getInt(_waterStorageKey) ?? 0) : 0;
      _waterGoal = (prefs.getInt(_waterGoalStorageKey) ?? 6).clamp(1, 20);
      _waterLoading = false;
    });
    if (savedDate != today) {
      await prefs.setInt(_waterStorageKey, 0);
      await prefs.setString(_waterDateStorageKey, today);
    }
  }

  Future<void> _addWater() async {
    if (_waterLoading) return;
    final prefs = await SharedPreferences.getInstance();
    final next = _waterCount + 1;
    await prefs.setInt(_waterStorageKey, next);
    await prefs.setString(_waterDateStorageKey, _waterDateKey);
    if (!mounted) return;
    setState(() => _waterCount = next);
    await _record('Vaso de agua', missionId: 'water');
  }

  Future<void> _removeWater() async {
    if (_waterCount <= 0 || _waterLoading) return;
    final next = _waterCount - 1;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_waterStorageKey, next);
    if (!mounted) return;
    setState(() => _waterCount = next);
  }

  Future<void> _changeWaterGoal() async {
    final field = TextEditingController(text: '$_waterGoal');
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFF6E8),
        title: const Text('Tu meta diaria',
            style: TextStyle(color: Color(0xFFD9799D))),
        content: TextField(
          controller: field,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
              labelText: 'Vasos que quieres registrar',
              helperText: 'Puedes cambiarla cuando quieras.',
              border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () {
                final parsed = int.tryParse(field.text.trim());
                if (parsed != null && parsed >= 1 && parsed <= 20) {
                  Navigator.pop(dialogContext, parsed);
                }
              },
              child: const Text('Guardar')),
        ],
      ),
    );
    field.dispose();
    if (value == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_waterGoalStorageKey, value);
    if (mounted) setState(() => _waterGoal = value);
  }

  Future<void> _record(String label, {String missionId = 'activity'}) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    await prefs.setString(
        'gisam_activity_last_day', '${now.year}-${now.month}-${now.day}');
    final history = prefs.getStringList('gisam_activity_history') ?? <String>[];
    history.insert(0, '${now.toIso8601String()}|$label|$missionId');
    await prefs.setStringList('gisam_activity_history', history);
    final count = prefs.getInt('gisam_activity_count') ?? 0;
    await prefs.setInt('gisam_activity_count', count + 1);
    if (widget.controller.missions
        .any((m) => m.id == missionId && !m.completed)) {
      try {
        await widget.controller.completeMission(missionId);
      } catch (_) {}
    }
    if (mounted) setState(() => _message = '$label guardado. ¡Buen trabajo!');
  }

  void _breathe() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    setState(() {
      _seconds = 60;
      _running = true;
      _phase = 'Inhala';
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _seconds--;
        _phase = (_seconds ~/ 4).isEven ? 'Inhala' : 'Exhala';
      });
      if (_seconds <= 0) {
        timer.cancel();
        setState(() => _running = false);
        _record('Respiración consciente', missionId: 'breathing');
      }
    });
  }

  Future<void> _openPrivateDiary() async {
    final userId = widget.controller.userId;
    if (userId.isEmpty || userId == 'usuario_demo') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Inicia sesión para usar tu diario privado en la nube.')),
        );
      }
      return;
    }

    final vault = DiaryVaultService(api: widget.controller.api, userId: userId);
    try {
      final configured = await vault.hasCloudKeyring();
      final unlocked = await vault.isUnlocked();
      if (!unlocked) {
        final passphrase = TextEditingController();
        final confirmation = TextEditingController();
        final legacyPrefs = await SharedPreferences.getInstance();
        final hasLegacyEntries =
            (legacyPrefs.getStringList('gisam_diary_entries') ?? []).isNotEmpty;
        if (!mounted) return;

        final accepted = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: const Color(0xFFFFF6E8),
            title:
                Text(configured ? 'Desbloquear diario' : 'Proteger tu diario'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    configured
                        ? 'Escribe tu frase privada de recuperación para abrir tus reflexiones.'
                        : 'Crea una frase privada de al menos 12 caracteres. Te permitirá recuperar tu diario en otro dispositivo.',
                  ),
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
                    const SizedBox(height: 12),
                    const Text(
                      'GISAM no puede recuperar esta frase. Guárdala en un lugar seguro.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8B5D5D)),
                    ),
                  ],
                  if (hasLegacyEntries) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Hay reflexiones antiguas guardadas localmente. No se subirán ni se borrarán automáticamente.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF795365)),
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

        if (!mounted) return;
        if (accepted != true) {
          passphrase.dispose();
          confirmation.dispose();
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

      if (!mounted) return;
      final legacyPrefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      var legacyEntries =
          legacyPrefs.getStringList('gisam_diary_entries') ?? <String>[];
      final messenger = ScaffoldMessenger.of(context);
      _activeDiaryVault = vault;
      var entriesFuture = vault.loadEntries();
      _diarySheetOpen = true;
      _selectedDiaryDate = DateTime.now();
      var diarySaving = false;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: const Color(0xFFFFF6E8),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, setSheetState) => Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: SizedBox(
              height: (MediaQuery.of(sheetContext).size.height -
                      MediaQuery.of(sheetContext).viewInsets.bottom -
                      44)
                  .clamp(220.0, 720.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Mi diario privado',
                          style: TextStyle(
                            color: Color(0xFFD9799D),
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Bloquear diario',
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.lock_outline_rounded),
                      ),
                    ],
                  ),
                  const Text(
                    'Tus reflexiones se cifran antes de salir del dispositivo.',
                    style: TextStyle(color: Color(0xFF827A68), fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF1E5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: const [
                          Icon(Icons.edit_note_rounded,
                              color: Color(0xFF477A62), size: 20),
                          SizedBox(width: 7),
                          Text('Una página nueva',
                              style: TextStyle(
                                  color: Color(0xFFD9799D),
                                  fontWeight: FontWeight.w800)),
                          Spacer(),
                          Text('Privado',
                              style: TextStyle(
                                  color: Color(0xFFD9799D), fontSize: 11)),
                          SizedBox(width: 4),
                          Icon(Icons.lock_rounded,
                              color: Color(0xFFD9799D), size: 14),
                        ]),
                        const SizedBox(height: 9),
                        TextField(
                          controller: _diary,
                          minLines: 3,
                          maxLines: 6,
                          maxLength: 3000,
                          keyboardType: TextInputType.multiline,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.newline,
                          decoration: InputDecoration(
                            hintText: '¿Qué pasó hoy? ¿Cómo te hizo sentir?',
                            hintStyle: const TextStyle(
                                color: Color(0xFF9A9A8B), fontSize: 13),
                            counterText: '',
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.all(14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: diarySaving || _diary.text.trim().isEmpty
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final text = _diary.text.trim();
                              setSheetState(() => diarySaving = true);
                              try {
                                await vault.save(text);
                                _diary.clear();
                                _selectedDiaryDate = DateTime.now();
                                setSheetState(() {
                                  entriesFuture = vault.loadEntries();
                                  diarySaving = false;
                                });
                                await _record('Diario', missionId: 'diary');
                              } catch (error) {
                                if (sheetContext.mounted) {
                                  setSheetState(() => diarySaving = false);
                                }
                                if (mounted) {
                                  messenger.showSnackBar(SnackBar(
                                      content:
                                          Text('No se pudo guardar: $error')));
                                }
                              }
                            },
                      icon: diarySaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.lock_rounded),
                      label: Text(
                          diarySaving ? 'Guardando...' : 'Guardar reflexión'),
                    ),
                  ),
                  if (legacyEntries.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEFCF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hay \${legacyEntries.length} reflexiones antiguas en este dispositivo.',
                            style: const TextStyle(
                              color: Color(0xFF795365),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            'Puedes cifrarlas y subirlas a tu diario privado. Cada copia local se elimina solo después de confirmar que se guardó cifrada.',
                            style: TextStyle(
                                color: Color(0xFF795365), fontSize: 11),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: sheetContext,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text(
                                      'Importar reflexiones antiguas'),
                                  content: Text(
                                    'Se cifrarán \${legacyEntries.length} entradas antes de subirlas. Cada entrada local se eliminará únicamente después de guardarse correctamente. ¿Continuar?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, false),
                                      child: const Text('Cancelar'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, true),
                                      child: const Text('Cifrar e importar'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true || !sheetContext.mounted) {
                                return;
                              }
                              var imported = 0;
                              try {
                                while (legacyEntries.isNotEmpty) {
                                  final raw = legacyEntries.first;
                                  final separator = raw.indexOf('|');
                                  final clearText = separator >= 0
                                      ? raw.substring(separator + 1)
                                      : raw;
                                  if (clearText.trim().isNotEmpty) {
                                    await vault.save(clearText);
                                  }
                                  legacyEntries = List<String>.of(legacyEntries)
                                    ..removeAt(0);
                                  await legacyPrefs.setStringList(
                                    'gisam_diary_entries',
                                    legacyEntries,
                                  );
                                  imported++;
                                }
                                setSheetState(
                                    () => entriesFuture = vault.loadEntries());
                                messenger.showSnackBar(
                                  SnackBar(
                                      content: Text(
                                          '$imported reflexiones importadas y cifradas.')),
                                );
                              } catch (error) {
                                setSheetState(() {});
                                messenger.showSnackBar(
                                  SnackBar(
                                      content: Text(
                                          'La importación se detuvo. Las entradas restantes siguen en el dispositivo: $error')),
                                );
                              }
                            },
                            icon: const Icon(Icons.enhanced_encryption_rounded),
                            label: const Text('Cifrar e importar'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Text(
                    'Tus reflexiones',
                    style: TextStyle(
                      color: Color(0xFFD9799D),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: FutureBuilder<List<DiaryEntry>>(
                      future: entriesFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return const Center(
                            child:
                                Text('No se pudieron descifrar las entradas.'),
                          );
                        }
                        final entries = snapshot.data ?? const <DiaryEntry>[];
                        final selectedEntries = entries.where((entry) {
                          final date = entry.createdAt.toLocal();
                          return date.year == _selectedDiaryDate.year &&
                              date.month == _selectedDiaryDate.month &&
                              date.day == _selectedDiaryDate.day;
                        }).toList();
                        if (entries.isEmpty) {
                          return const Center(
                            child: Text(
                                'Todavía no tienes reflexiones guardadas.'),
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF1E5),
                                borderRadius: BorderRadius.circular(17),
                              ),
                              child: Row(children: [
                                IconButton(
                                  tooltip: 'Día anterior',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setSheetState(() {
                                    _selectedDiaryDate = _selectedDiaryDate
                                        .subtract(const Duration(days: 1));
                                  }),
                                  icon: const Icon(Icons.chevron_left_rounded,
                                      color: Color(0xFFD9799D)),
                                ),
                                Expanded(
                                    child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  child: Text(
                                    MaterialLocalizations.of(sheetContext)
                                        .formatMediumDate(_selectedDiaryDate),
                                    key: ValueKey(
                                        '${_selectedDiaryDate.year}-${_selectedDiaryDate.month}-${_selectedDiaryDate.day}'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: Color(0xFFD9799D),
                                        fontWeight: FontWeight.w800),
                                  ),
                                )),
                                IconButton(
                                  tooltip: 'Día siguiente',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: DateUtils.isSameDay(
                                              _selectedDiaryDate,
                                              DateTime.now()) ||
                                          _selectedDiaryDate
                                              .isAfter(DateTime.now())
                                      ? null
                                      : () => setSheetState(() {
                                            _selectedDiaryDate =
                                                _selectedDiaryDate.add(
                                                    const Duration(days: 1));
                                          }),
                                  icon: const Icon(Icons.chevron_right_rounded,
                                      color: Color(0xFFD9799D)),
                                ),
                                IconButton(
                                  tooltip: 'Elegir fecha',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () async {
                                    final picked = await showDatePicker(
                                      context: sheetContext,
                                      initialDate: _selectedDiaryDate,
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime.now(),
                                      locale: const Locale('es'),
                                    );
                                    if (picked != null) {
                                      setSheetState(
                                          () => _selectedDiaryDate = picked);
                                    }
                                  },
                                  icon: const Icon(Icons.calendar_month_rounded,
                                      color: Color(0xFF477A62)),
                                ),
                                TextButton(
                                  onPressed: DateUtils.isSameDay(
                                          _selectedDiaryDate, DateTime.now())
                                      ? null
                                      : () => setSheetState(() =>
                                          _selectedDiaryDate = DateTime.now()),
                                  child: const Text('Hoy'),
                                ),
                              ]),
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  child: selectedEntries.isEmpty
                                      ? const Center(
                                          key: ValueKey('diary-empty'),
                                          child: Text(
                                              'No hay entradas para este día. Elige otra fecha o escribe una nueva.',
                                              textAlign: TextAlign.center))
                                      : ListView.separated(
                                          key: ValueKey(
                                              'diary-${_selectedDiaryDate.year}-${_selectedDiaryDate.month}-${_selectedDiaryDate.day}'),
                                          itemCount: selectedEntries.length,
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(height: 8),
                                          itemBuilder: (context, index) {
                                            final entry =
                                                selectedEntries[index];
                                            return Container(
                                              padding: const EdgeInsets.all(13),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          entry.createdAt
                                                              .toLocal()
                                                              .toString()
                                                              .split('.')
                                                              .first,
                                                          style:
                                                              const TextStyle(
                                                            color: Color(
                                                                0xFF897D75),
                                                            fontSize: 10,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            height: 5),
                                                        Text(
                                                          entry.text,
                                                          style:
                                                              const TextStyle(
                                                            color: Color(
                                                                0xFFD9799D),
                                                            fontSize: 13,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  IconButton(
                                                    tooltip:
                                                        'Eliminar reflexión',
                                                    onPressed: () async {
                                                      await vault
                                                          .delete(entry.id);
                                                      setSheetState(() =>
                                                          entriesFuture = vault
                                                              .loadEntries());
                                                    },
                                                    icon: const Icon(
                                                      Icons
                                                          .delete_outline_rounded,
                                                      color: Color(0xFF897D75),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                        )),
                            ),
                          ],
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
      _diarySheetOpen = false;
    } catch (error) {
      _diarySheetOpen = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo abrir el diario privado: $error')),
        );
      }
    } finally {
      await vault.lock();
      _activeDiaryVault = null;
      _diary.clear();
    }
  }

  Future<void> _openHistory() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    var selectedDate = DateTime.now();
    var selectedFilter = 'Todo';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFF6E8),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final raw =
              prefs.getStringList('gisam_activity_history') ?? <String>[];
          final all = raw
              .map((value) {
                final parts = value.split('|');
                if (parts.length < 3) return null;
                final date = DateTime.tryParse(parts[0]);
                if (date == null) return null;
                return (date: date, title: parts[1], id: parts[2]);
              })
              .whereType<({DateTime date, String title, String id})>()
              .toList();
          final filtered = all.where((entry) {
            final sameDay = entry.date.year == selectedDate.year &&
                entry.date.month == selectedDate.month &&
                entry.date.day == selectedDate.day;
            final sameType = selectedFilter == 'Todo' ||
                (selectedFilter == 'Diario' && entry.id == 'diary') ||
                (selectedFilter == 'Gratitud' && entry.id == 'gratitude') ||
                (selectedFilter == 'Bienestar' && entry.id == 'breathing') ||
                (selectedFilter == 'Otros' &&
                    !['diary', 'gratitude', 'breathing'].contains(entry.id));
            return sameDay && sameType;
          }).toList();
          final monthCount = all
              .where((entry) =>
                  entry.date.year == selectedDate.year &&
                  entry.date.month == selectedDate.month)
              .length;
          return Padding(
            padding: EdgeInsets.fromLTRB(
                20, 22, 20, MediaQuery.of(sheetContext).viewInsets.bottom + 24),
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * .76,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Mi historial 🌿',
                        style: TextStyle(
                            color: Color(0xFFD9799D),
                            fontSize: 23,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    const Text(
                        'Un registro de los pequeños pasos que has dado.',
                        style:
                            TextStyle(color: Color(0xFF827A68), fontSize: 12)),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                          child: _HistoryStat(
                              label: 'Este mes',
                              value: '$monthCount',
                              icon: Icons.calendar_month_rounded)),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _HistoryStat(
                              label: 'Registrados',
                              value: '${all.length}',
                              icon: Icons.auto_awesome_rounded)),
                    ]),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                          color: const Color(0xFFEAF1E5),
                          borderRadius: BorderRadius.circular(16)),
                      child: Row(children: [
                        const Icon(Icons.event_available_rounded,
                            color: Color(0xFFD9799D)),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(
                                '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                                style: const TextStyle(
                                    color: Color(0xFFD9799D),
                                    fontWeight: FontWeight.w700))),
                        TextButton(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                  context: sheetContext,
                                  initialDate: selectedDate,
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime.now()
                                      .add(const Duration(days: 3650)));
                              if (picked != null) {
                                setSheetState(() => selectedDate = picked);
                              }
                            },
                            child: const Text('Cambiar día')),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                        spacing: 7,
                        children:
                            ['Todo', 'Diario', 'Gratitud', 'Bienestar', 'Otros']
                                .map((filter) => ChoiceChip(
                                      label: Text(filter),
                                      selected: selectedFilter == filter,
                                      onSelected: (_) => setSheetState(
                                          () => selectedFilter = filter),
                                      selectedColor: const Color(0xFFC8DEC5),
                                      backgroundColor: Colors.white,
                                      labelStyle: const TextStyle(
                                          color: Color(0xFFD9799D),
                                          fontSize: 11),
                                    ))
                                .toList()),
                    const SizedBox(height: 8),
                    Expanded(
                        child: filtered.isEmpty
                            ? const Center(
                                child: Text(
                                    'Todavía no hay actividades registradas para este día. Cada pequeño paso cuenta.'))
                            : ListView.separated(
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final entry = filtered[index];
                                  final icon = entry.id == 'diary'
                                      ? Icons.menu_book_rounded
                                      : entry.id == 'gratitude'
                                          ? Icons.favorite_rounded
                                          : entry.id == 'breathing'
                                              ? Icons.air_rounded
                                              : Icons.spa_rounded;
                                  final tint = entry.id == 'gratitude'
                                      ? const Color(0xFFE9A9B7)
                                      : const Color(0xFFE9A9B7);
                                  return Container(
                                    padding: const EdgeInsets.all(13),
                                    decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius:
                                            BorderRadius.circular(16)),
                                    child: Row(children: [
                                      Container(
                                          width: 38,
                                          height: 38,
                                          decoration: const BoxDecoration(
                                              color: Color(0xFFEAF1E5),
                                              shape: BoxShape.circle),
                                          child: Icon(icon,
                                              color: tint, size: 20)),
                                      const SizedBox(width: 11),
                                      Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                            Text(entry.title,
                                                style: const TextStyle(
                                                    color: Color(0xFFD9799D),
                                                    fontWeight:
                                                        FontWeight.w700)),
                                            Text(
                                                entry.date
                                                    .toLocal()
                                                    .toString()
                                                    .substring(11, 16),
                                                style: const TextStyle(
                                                    color: Color(0xFF938A78),
                                                    fontSize: 11)),
                                          ])),
                                      const Icon(Icons.check_circle_rounded,
                                          color: Color(0xFFE9A9B7), size: 19),
                                    ]),
                                  );
                                })),
                    const Text(
                        'Las entradas del Diario permanecen protegidas y solo se consultan al desbloquearlo.',
                        style:
                            TextStyle(color: Color(0xFF938A78), fontSize: 10)),
                  ]),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openGratitude() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => GratitudePage(
          controller: widget.controller,
          onSaved: () => _record('Gratitud', missionId: 'gratitude'),
        ),
      ),
    );
  }

  Widget _buildWaterPanel() {
    final progress = (_waterCount / _waterGoal).clamp(0.0, 1.0);
    final plant = _waterCount == 0
        ? '🌱'
        : _waterCount < (_waterGoal * .35)
            ? '🌿'
            : _waterCount < (_waterGoal * .7)
                ? '🪴'
                : _waterCount < _waterGoal
                    ? '🌳'
                    : '🌸';
    final message = _waterCount == 0
        ? 'Tu plantita espera su primer registro.'
        : _waterCount < _waterGoal
            ? '¡Va creciendo! Cada registro suma.'
            : '¡Meta personal alcanzada! Tu jardín floreció.';

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE4F2E3), Color(0xFFF8F0DE)],
        ),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: const Color(0xFFD0E2C9)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('HIDRATACIÓN',
                    style: TextStyle(
                        color: Color(0xFFD9799D),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1)),
                SizedBox(height: 4),
                Text('Mi agua de hoy',
                    style: TextStyle(
                        color: Color(0xFFD9799D),
                        fontSize: 19,
                        fontWeight: FontWeight.w900)),
              ])),
          IconButton(
            tooltip: 'Cambiar meta personal',
            onPressed: _changeWaterGoal,
            icon: const Icon(Icons.tune_rounded, color: Color(0xFF477A4C)),
          ),
        ]),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(_waterLoading ? 'Cargando...' : '$_waterCount vasos',
                    style: const TextStyle(
                        color: Color(0xFFD9799D),
                        fontSize: 27,
                        fontWeight: FontWeight.w900)),
                Text('Meta personal: $_waterGoal vasos',
                    style: const TextStyle(
                        color: Color(0xFF788274), fontSize: 12)),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: _waterLoading ? null : progress,
                    minHeight: 10,
                    backgroundColor: Colors.white.withValues(alpha: .8),
                    color: const Color(0xFFE9A9B7),
                  ),
                ),
                const SizedBox(height: 7),
                Text(message,
                    style: const TextStyle(
                        color: Color(0xFFD9799D),
                        fontSize: 11,
                        fontWeight: FontWeight.w600)),
              ])),
          const SizedBox(width: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: Container(
              key: ValueKey(plant),
              width: 100,
              height: 108,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .72),
                  borderRadius: BorderRadius.circular(23)),
              child: Text(plant, style: const TextStyle(fontSize: 58)),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
              child: FilledButton.icon(
            onPressed: _waterLoading ? null : _addWater,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF477A62),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            icon: const Icon(Icons.water_drop_rounded),
            label: const Text('Ya tomé agua'),
          )),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'Deshacer último registro',
            onPressed: _waterCount > 0 && !_waterLoading ? _removeWater : null,
            style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF477A62)),
            icon: const Icon(Icons.undo_rounded),
          ),
        ]),
        const SizedBox(height: 7),
        const Text(
            'Registra cada vez que bebas agua. La meta es personal y puedes ajustarla.',
            style: TextStyle(color: Color(0xFF938A78), fontSize: 10)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFD9799D), Color(0xFFE9A9B7)],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFD9799D).withValues(alpha: .13),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Stack(children: [
                  Positioned(
                    right: -5,
                    top: -12,
                    child: Icon(Icons.local_florist_rounded,
                        size: 112, color: Colors.white.withValues(alpha: .10)),
                  ),
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.wb_sunny_rounded,
                              color: Color(0xFFFFE7A8), size: 17),
                          const SizedBox(width: 7),
                          Text('TU ESPACIO DE BIENESTAR',
                              style: TextStyle(
                                  color: Colors.white.withValues(alpha: .85),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.2)),
                        ]),
                        const SizedBox(height: 12),
                        const Text('Cultiva tu\nbienestar 🌷',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 27,
                                height: 1.08,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 9),
                        Text(
                            'Pequeños momentos para cuidar de ti, a tu propio ritmo.',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: .88),
                                fontSize: 12,
                                height: 1.4)),
                        const SizedBox(height: 15),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .16),
                              borderRadius: BorderRadius.circular(30)),
                          child: Text(
                              DateUtils.dateOnly(DateTime.now())
                                  .toString()
                                  .split(' ')
                                  .first,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ]),
                ]),
              ),
              const SizedBox(height: 18),
              Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      color: const Color(0xFFEAF1E5),
                      borderRadius: BorderRadius.circular(25)),
                  child: Row(children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          const Text('UN MOMENTO PARA TI',
                              style: TextStyle(
                                  color: Color(0xFFD9799D),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .7)),
                          const SizedBox(height: 8),
                          const Text('Respira y florece',
                              style: TextStyle(
                                  color: Color(0xFFD9799D),
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 5),
                          Text(
                              _running
                                  ? '$_phase · $_seconds segundos'
                                  : 'Una pausa breve puede cambiar tu día.',
                              style: const TextStyle(
                                  color: Color(0xFF788274), fontSize: 13)),
                          const SizedBox(height: 13),
                          FilledButton(
                              onPressed: _breathe,
                              style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFD9799D)),
                              child: Text(
                                  _running ? 'Pausar' : 'Comenzar · 1 min')),
                        ])),
                    const SizedBox(width: 8),
                    Container(
                        width: 88,
                        height: 96,
                        decoration: BoxDecoration(
                            color: const Color(0xFFFFF6E8),
                            borderRadius: BorderRadius.circular(22)),
                        child: const Icon(Icons.menu_book_rounded,
                            size: 52, color: Color(0xFFE9A9B7))),
                  ])),
              const SizedBox(height: 16),
              _buildWaterPanel(),
              const SizedBox(height: 16),
              _ActivityTile(
                  letter: 'H',
                  title: 'Mi historial',
                  subtitle: 'Revisa tus pasos y momentos por fecha',
                  duration: 'Tu recorrido',
                  tint: const Color(0xFFEAF1E5),
                  onTap: _openHistory),
              const SizedBox(height: 18),
              const Text('Explora actividades',
                  style: TextStyle(
                      color: Color(0xFFD9799D),
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              _ActivityTile(
                  letter: 'R',
                  title: 'Respiración',
                  subtitle: 'Encuentra tu ritmo',
                  duration: '1 minuto',
                  tint: const Color(0xFFE5F0E1),
                  onTap: _breathe),
              const SizedBox(height: 10),
              _ActivityTile(
                  letter: 'D',
                  title: 'Diario',
                  subtitle: 'Pon en palabras lo que sientes',
                  duration: '5 min',
                  tint: const Color(0xFFF8E7EA),
                  onTap: _openPrivateDiary),
              const SizedBox(height: 10),
              _ActivityTile(
                  letter: 'G',
                  title: 'Gratitud',
                  subtitle: 'Reconoce algo bueno de hoy',
                  duration: '2 min',
                  tint: const Color(0xFFFFEFCF),
                  onTap: _openGratitude),
              if (_message != null) ...[
                const SizedBox(height: 14),
                Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                        color: const Color(0xFFEAF1E5),
                        borderRadius: BorderRadius.circular(16)),
                    child: Text(_message!,
                        style: const TextStyle(
                            color: Color(0xFFD9799D),
                            fontWeight: FontWeight.w700))),
              ],
              const SizedBox(height: 18),
              const Text(
                  'El diario se cifra antes de sincronizarse; Gratitud se conserva en este dispositivo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF938A78), fontSize: 11)),
            ]),
      );
}

class _HistoryStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _HistoryStat(
      {required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(icon, color: const Color(0xFFE9A9B7), size: 20),
          const SizedBox(width: 8),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(value,
                    style: const TextStyle(
                        color: Color(0xFFD9799D),
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                Text(label,
                    style: const TextStyle(
                        color: Color(0xFF938A78), fontSize: 10)),
              ])),
        ]),
      );
}

class _ActivityTile extends StatelessWidget {
  final String letter, title, subtitle, duration;
  final Color tint;
  final VoidCallback onTap;
  const _ActivityTile(
      {required this.letter,
      required this.title,
      required this.subtitle,
      required this.duration,
      required this.tint,
      required this.onTap});
  @override
  Widget build(BuildContext context) {
    final icon = switch (title) {
      'Mi historial' => Icons.auto_stories_rounded,
      'Respiración' => Icons.air_rounded,
      'Diario' => Icons.menu_book_rounded,
      'Gratitud' => Icons.favorite_rounded,
      _ => Icons.spa_rounded,
    };
    return Material(
      color: const Color(0xFFFFFCF6),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(children: [
              Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration:
                      BoxDecoration(color: tint, shape: BoxShape.circle),
                  child: Icon(icon, color: const Color(0xFFD9799D), size: 22)),
              const SizedBox(width: 13),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        style: const TextStyle(
                            color: Color(0xFFD9799D),
                            fontWeight: FontWeight.w800,
                            fontSize: 16)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: const TextStyle(
                            color: Color(0xFF827A68), fontSize: 12)),
                    const SizedBox(height: 5),
                    Text(duration,
                        style: const TextStyle(
                            color: Color(0xFF897D75),
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ])),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFFE9A9B7)),
            ]),
          )),
    );
  }
}
