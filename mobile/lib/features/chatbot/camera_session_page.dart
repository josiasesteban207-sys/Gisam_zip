import 'dart:async';
import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../core/gisam_controller.dart';
import '../../core/services/camera_file_cleanup.dart';

class CameraSessionPage extends StatefulWidget {
  final GisamController controller;

  const CameraSessionPage({super.key, required this.controller});

  @override
  State<CameraSessionPage> createState() => _CameraSessionPageState();
}

class _CameraSessionPageState extends State<CameraSessionPage>
    with WidgetsBindingObserver {
  CameraController? _camera;
  bool _initializing = false;
  bool _analyzing = false;
  bool _cameraPaused = false;
  int _cameraGeneration = 0;
  String? _error;
  Map<String, dynamic>? _result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initializeCamera());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_stopCamera());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_initializeCamera());
    }
  }

  Future<void> _initializeCamera() async {
    if (_initializing || !mounted || _camera != null) return;
    _initializing = true;
    final generation = ++_cameraGeneration;
    if (mounted) setState(() => _error = null);
    try {
      final cameras = await availableCameras();
      if (!mounted || generation != _cameraGeneration) return;
      if (cameras.isEmpty) {
        throw StateError('Este dispositivo no tiene una cámara disponible.');
      }
      final selected = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted || generation != _cameraGeneration) {
        await controller.dispose();
        return;
      }
      setState(() {
        _camera = controller;
        _cameraPaused = false;
        _error = null;
      });
    } on CameraException catch (error) {
      if (mounted) {
        setState(() {
          _cameraPaused = false;
          _error = _cameraErrorMessage(error);
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _cameraPaused = false;
          _error = error.toString();
        });
      }
    } finally {
      if (generation == _cameraGeneration) {
        _initializing = false;
      }
    }
  }

  Future<void> _stopCamera() async {
    // Invalidate any in-flight availableCameras()/initialize() operation.
    _cameraGeneration++;
    _initializing = false;
    final current = _camera;
    _camera = null;
    if (mounted) setState(() => _cameraPaused = true);
    await current?.dispose();
  }

  Future<void> _analyzeFrame() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized || _analyzing) return;
    setState(() {
      _analyzing = true;
      _result = null;
      _error = null;
    });

    try {
      // The backend needs three independent observations. They are grouped
      // by a per-user, per-session ID and never shared across accounts.
      final sessionId = DateTime.now().microsecondsSinceEpoch.toString();
      Map<String, dynamic> result = const <String, dynamic>{};
      for (var observation = 0; observation < 3; observation++) {
        if (!mounted || !identical(_camera, camera)) return;
        final photo = await camera.takePicture();
        late final List<int> bytes;
        try {
          bytes = await photo.readAsBytes();
        } finally {
          await deleteCameraFile(photo.path);
        }

        result = await widget.controller.api.analyzeEmotion(
          base64Encode(bytes),
          sessionId: sessionId,
        );
        if (result['valid'] == true || result['face_detected'] != true) {
          break;
        }
        if (observation < 2) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
      }
      if (!mounted) return;
      setState(() => _result = result);
    } on CameraException catch (error) {
      if (mounted) setState(() => _error = _cameraErrorMessage(error));
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'No se pudo analizar la imagen. Puedes continuar sin cámara.');
      }
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  String _cameraErrorMessage(CameraException error) {
    if (error.code.contains('access') || error.code.contains('permission')) {
      return 'No hay permiso para usar la cámara. Puedes habilitarlo en los ajustes del dispositivo.';
    }
    return 'No se pudo iniciar la cámara. Comprueba que otra aplicación no la esté utilizando.';
  }

  void _useSignal() {
    final result = _result;
    if (result == null ||
        result['valid'] != true ||
        result['face_detected'] != true) {
      return;
    }
    Navigator.of(context).pop(result);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraGeneration++;
    final current = _camera;
    _camera = null;
    if (current != null) unawaited(current.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final validSignal =
        _result?['valid'] == true && _result?['face_detected'] == true;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF6E8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFF6E8),
        foregroundColor: const Color(0xFFD9799D),
        title: const Text('Sesión de cámara',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF1E5),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Text(
                'La cámara solo funciona en esta pantalla y se detiene cuando sales o GISAM pasa a segundo plano. No analiza automáticamente: tú decides cuándo tomar una imagen.',
                style: TextStyle(
                    color: Color(0xFFD9799D), fontSize: 12, height: 1.4),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  Icons.circle,
                  size: 10,
                  color: camera != null
                      ? const Color(0xFF3D9562)
                      : const Color(0xFFB5A995),
                ),
                const SizedBox(width: 7),
                Text(
                  camera != null
                      ? 'Cámara activa · sesión visible'
                      : 'Cámara detenida',
                  style: const TextStyle(
                      color: Color(0xFFD9799D), fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: camera != null && camera.value.isInitialized
                    ? CameraPreview(camera)
                    : Container(
                        color: const Color(0xFFE9E4D8),
                        alignment: Alignment.center,
                        child: _initializing
                            ? const CircularProgressIndicator()
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _cameraPaused
                                        ? Icons.pause_circle_outline
                                        : Icons.camera_alt_outlined,
                                    size: 46,
                                    color: const Color(0xFF7A897A),
                                  ),
                                  const SizedBox(height: 10),
                                  const Text('La vista previa no está activa'),
                                  if (_error != null) ...[
                                    const SizedBox(height: 8),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 18),
                                      child: Text(_error!,
                                          textAlign: TextAlign.center),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  FilledButton.tonal(
                                    onPressed: _initializing
                                        ? null
                                        : _initializeCamera,
                                    child: const Text('Activar cámara'),
                                  ),
                                ],
                              ),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: camera == null || _analyzing ? null : _analyzeFrame,
              icon: _analyzing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.center_focus_strong_rounded),
              label: Text(
                _analyzing ? 'Analizando 3 capturas...' : 'Analizar 3 capturas',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Color(0xFF9B4E58))),
            ],
            if (_result != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  _result!['face_detected'] != true
                      ? 'No se detectó un rostro claro. Puedes volver a intentarlo o continuar sin cámara.'
                      : _result!['valid'] != true
                          ? 'La imagen no produjo una señal suficientemente consistente. No se utilizará como contexto.'
                          : 'Señal orientativa estimada: ${_result!['emotion']}. No es un diagnóstico y no determina cómo te sientes. Tú decides si quieres compartir esta pista con GISAM Bienestar.',
                  style: const TextStyle(color: Color(0xFFD9799D), height: 1.4),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (validSignal)
              OutlinedButton.icon(
                onPressed: _useSignal,
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Usar señal opcional en el chat'),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cerrar sesión de cámara'),
            ),
          ],
        ),
      ),
    );
  }
}
