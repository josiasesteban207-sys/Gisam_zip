import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/gisam_controller.dart';
import '../../core/gisam_page_header.dart';

class FriendsPage extends StatefulWidget {
  final GisamController controller;
  final Future<void> Function()? onSignIn;

  const FriendsPage({
    super.key,
    required this.controller,
    this.onSignIn,
  });

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final _friendId = TextEditingController();
  bool _submitting = false;
  bool _signingIn = false;

  @override
  void dispose() {
    _friendId.dispose();
    super.dispose();
  }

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

  Future<void> _showMyQr() async {
    if (widget.controller.userId == 'usuario_demo') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inicia sesión para crear tu QR.')),
      );
      return;
    }
    try {
      final invite = await widget.controller.api.createFriendInvite();
      final token = invite['token']!;
      final publicUuid = invite['uuid']!;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          child: SizedBox(
            width: 300,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Tu código de amistad',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: SizedBox(
                      width: 220,
                      height: 220,
                      child: QrImageView(
                        data: 'GISAM:INVITE:$token',
                        backgroundColor: Colors.white,
                        errorCorrectionLevel: QrErrorCorrectLevel.M,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Tu UUID público de GISAM',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    publicUuid,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: publicUuid));
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('UUID copiado.')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copiar UUID'),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'El QR vence en 5 minutos. El UUID permanece asociado a tu '
                    'cuenta de GISAM y se sincroniza en la nube.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cerrar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo crear el QR: $error')),
      );
    }
  }

  Future<void> _scanFriendQr() async {
    if (widget.controller.userId == 'usuario_demo') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inicia sesión para escanear un QR.')),
      );
      return;
    }
    final token = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _FriendQrScannerPage()),
    );
    if (token == null || !mounted) return;
    try {
      if (token.startsWith('GISAM:UUID:')) {
        final publicUuid = token.substring('GISAM:UUID:'.length);
        await widget.controller.addFriend(publicUuid);
      } else {
        await widget.controller.api.acceptFriendInvite(token);
        await widget.controller.refreshProfile();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('¡Amistad conectada correctamente!')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo aceptar el QR: $error')),
      );
    }
  }

  Future<void> _addFriend() async {
    final friendId = _friendId.text.trim();
    if (friendId.isEmpty || _submitting) return;
    if (widget.controller.userId == 'usuario_demo') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inicia sesión para agregar amistades.')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.controller.addFriend(friendId);
      _friendId.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Amigo agregado correctamente.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'No se pudo agregar. Revisa el identificador y la conexión. ($error)'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final friends = widget.controller.friends;
    final needsAccount = widget.controller.userId == 'usuario_demo';
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Amigos'),
        centerTitle: false,
      ),
      body: RefreshIndicator(
        onRefresh: widget.controller.refreshProfile,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            const GisamPageHeader(
              title: 'Amistades que florecen',
              subtitle: 'Conecta con personas de la comunidad GISAM',
              asset: 'assets/themes/comunidad/Amigos.jpg',
              fallbackIcon: Icons.people_alt_rounded,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colors.primaryContainer.withValues(alpha: .86),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Icon(Icons.people_alt_rounded,
                      size: 38, color: colors.primary),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Acompañarse hace bien',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text('Conecta con personas de tu comunidad GISAM.'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _showMyQr,
                    icon: const Icon(Icons.qr_code_2_rounded),
                    label: const Text('Mi QR'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _scanFriendQr,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: const Text('Escanear'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (needsAccount)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.lock_outline, color: colors.primary),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Inicia sesión para guardar y sincronizar tus amistades.',
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: _signingIn ? null : _signIn,
                        child: Text(_signingIn ? 'Conectando…' : 'Entrar'),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Agregar una amistad',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pega el UUID público de su perfil GISAM para conectar la amistad.',
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _friendId,
                      enabled: !needsAccount && !_submitting,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addFriend(),
                      decoration: const InputDecoration(
                        labelText: 'UUID público de GISAM',
                        hintText: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
                        prefixIcon: Icon(Icons.fingerprint_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed:
                            needsAccount || _submitting ? null : _addFriend,
                        icon: Icon(_submitting
                            ? Icons.hourglass_top
                            : Icons.person_add_alt_1),
                        label:
                            Text(_submitting ? 'Agregando…' : 'Agregar amigo'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tus amistades',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${friends.length}',
                    style: TextStyle(
                      color: colors.onSecondaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (friends.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 26,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.group_add_outlined,
                        size: 42,
                        color: colors.primary,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Tu círculo empieza aquí',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Cuando agregues a alguien, aparecerá en esta lista.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            ...friends.map((friend) {
              final item = friend as Map<String, dynamic>;
              final id = item['id']?.toString() ?? 'Usuario GISAM';
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colors.secondaryContainer,
                      child: Text(
                        id.isEmpty ? '?' : id.substring(0, 1).toUpperCase(),
                        style: TextStyle(
                          color: colors.onSecondaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    title: Text(
                      id,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: item['created_at'] == null
                        ? const Text('Conectado en GISAM')
                        : Text('Amistad desde ${item['created_at']}'),
                    trailing:
                        Icon(Icons.favorite_outline, color: colors.secondary),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _FriendQrScannerPage extends StatefulWidget {
  const _FriendQrScannerPage();

  @override
  State<_FriendQrScannerPage> createState() => _FriendQrScannerPageState();
}

class _FriendQrScannerPageState extends State<_FriendQrScannerPage> {
  bool _handled = false;

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value == null || value.isEmpty) continue;
      const invitePrefix = 'GISAM:INVITE:';
      if (value.startsWith(invitePrefix)) {
        final token = value.substring(invitePrefix.length).trim();
        if (token.length < 10) continue;
        _handled = true;
        Navigator.of(context).pop(token);
        return;
      }
      // Support legacy profile QRs that contain the public UUID directly.
      final publicUuid = value.startsWith('GISAM:UUID:')
          ? value.substring('GISAM:UUID:'.length).trim()
          : value;
      final isPublicUuid = RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89aAbB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
      ).hasMatch(publicUuid);
      if (!isPublicUuid) continue;
      _handled = true;
      Navigator.of(context).pop('GISAM:UUID:$publicUuid');
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Escanear código GISAM')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            onDetect: _onDetect,
            errorBuilder: (context, error, child) => Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.camera_alt_outlined, size: 44),
                    const SizedBox(height: 12),
                    const Text(
                      'No se pudo iniciar la cámara. Revisa el permiso de cámara '
                      'de GISAM en los ajustes del dispositivo.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      error.errorCode.name,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  border: Border.all(color: colors.primary, width: 4),
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 34,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .72),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Centra el código QR dentro del marco. Solo se aceptan '
                  'invitaciones GISAM vigentes.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
