import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import 'api_service.dart';

class DiaryEntry {
  final String id;
  final String text;
  final DateTime createdAt;

  const DiaryEntry({
    required this.id,
    required this.text,
    required this.createdAt,
  });
}

/// End-to-end encryption for the personal diary.
///
/// The API and Supabase receive ciphertext only. The random data key is
/// held only in memory while the diary is unlocked and wrapped for recovery
/// using a passphrase that is never sent to the server.
class DiaryVaultService {
  static const int _iterations = 600000;
  static const int _keyVersion = 1;
  List<int>? _sessionKey;

  final ApiService api;
  final String userId;

  DiaryVaultService({required this.api, required this.userId});

  final _aes = AesGcm.with256bits();

  Future<bool> hasCloudKeyring() async => await api.getDiaryKeyring() != null;

  Future<bool> isUnlocked() async => _sessionKey != null;

  Future<void> setup(String passphrase) async {
    _validatePassphrase(passphrase);
    if (await hasCloudKeyring()) {
      throw StateError('Este diario ya estÃ¡ configurado. DesbloquÃ©alo.');
    }

    final dataKey = _randomBytes(32);
    final salt = _randomBytes(16);
    final wrapNonce = _randomBytes(12);
    final wrappingKey = await _deriveWrappingKey(passphrase, salt);
    final wrapped = await _aes.encrypt(
      dataKey,
      secretKey: wrappingKey,
      nonce: wrapNonce,
      aad: utf8.encode('gisam:diary-key:v1:$userId'),
    );

    await api.createDiaryKeyring({
      'wrapped_key':
          base64.encode([...wrapped.cipherText, ...wrapped.mac.bytes]),
      'wrap_nonce': base64.encode(wrapNonce),
      'kdf_salt': base64.encode(salt),
      'kdf_iterations': _iterations,
      'key_version': _keyVersion,
    });
    _sessionKey = List<int>.of(dataKey);
  }

  Future<void> unlock(String passphrase) async {
    _validatePassphrase(passphrase);
    final keyring = await api.getDiaryKeyring();
    if (keyring == null) {
      throw StateError('El diario todavÃ­a no tiene una llave configurada.');
    }
    final iterations = keyring['kdf_iterations'] as int;
    if (iterations < 100000 || iterations > 2000000) {
      throw const FormatException('ConfiguraciÃ³n de cifrado no vÃ¡lida.');
    }

    final salt = base64.decode(keyring['kdf_salt'] as String);
    final nonce = base64.decode(keyring['wrap_nonce'] as String);
    final packed = base64.decode(keyring['wrapped_key'] as String);
    if (packed.length < 48 || nonce.length != 12 || salt.length < 16) {
      throw const FormatException('Llavero cifrado daÃ±ado.');
    }
    final wrappingKey = await _deriveWrappingKey(passphrase, salt, iterations);
    final wrapped = SecretBox(
      packed.sublist(0, packed.length - 16),
      nonce: nonce,
      mac: Mac(packed.sublist(packed.length - 16)),
    );
    try {
      final dataKey = await _aes.decrypt(
        wrapped,
        secretKey: wrappingKey,
        aad: utf8.encode('gisam:diary-key:v1:$userId'),
      );
      if (dataKey.length != 32) {
        throw const FormatException('La llave recuperada no es vÃ¡lida.');
      }
      _sessionKey = List<int>.of(dataKey);
    } on SecretBoxAuthenticationError {
      throw const FormatException('Frase de recuperaciÃ³n incorrecta.');
    }
  }

  Future<void> lock() async {
    _sessionKey = null;
  }

  Future<void> save(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final key = await _readDataKey();
    final id = _uuidV4();
    final nonce = _randomBytes(12);
    final box = await _aes.encrypt(
      utf8.encode(clean),
      secretKey: SecretKey(key),
      nonce: nonce,
      aad: utf8.encode('gisam:diary:v1:$userId:$id'),
    );
    await api.createDiaryEntry({
      'id': id,
      'ciphertext': base64.encode([...box.cipherText, ...box.mac.bytes]),
      'nonce': base64.encode(nonce),
      'key_version': _keyVersion,
    });
  }

  Future<List<DiaryEntry>> loadEntries() async {
    final key = await _readDataKey();
    final rows = await api.getDiaryEntries();
    final entries = <DiaryEntry>[];
    for (final row in rows) {
      final id = row['id'] as String;
      final packed = base64.decode(row['ciphertext'] as String);
      final nonce = base64.decode(row['nonce'] as String);
      if (packed.length < 16 || nonce.length != 12) continue;
      final box = SecretBox(
        packed.sublist(0, packed.length - 16),
        nonce: nonce,
        mac: Mac(packed.sublist(packed.length - 16)),
      );
      try {
        final clear = await _aes.decrypt(
          box,
          secretKey: SecretKey(key),
          aad: utf8.encode('gisam:diary:v1:$userId:$id'),
        );
        entries.add(DiaryEntry(
          id: id,
          text: utf8.decode(clear),
          createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
        ));
      } on SecretBoxAuthenticationError {
        // Never show unauthenticated or tampered content.
        continue;
      }
    }
    return entries;
  }

  Future<void> delete(String entryId) => api.deleteDiaryEntry(entryId);

  Future<List<int>> _readDataKey() async {
    final key = _sessionKey;
    if (key == null || key.length != 32) {
      throw StateError('Desbloquea tu diario antes de continuar.');
    }
    return List<int>.of(key);
  }

  Future<SecretKey> _deriveWrappingKey(
    String passphrase,
    List<int> salt, [
    int iterations = _iterations,
  ]) {
    final kdf = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
  }

  static void _validatePassphrase(String value) {
    if (value.trim().length < 12) {
      throw ArgumentError(
          'Usa una frase de recuperaciÃ³n de al menos 12 caracteres.');
    }
  }

  static List<int> _randomBytes(int count) {
    final random = Random.secure();
    return List<int>.generate(count, (_) => random.nextInt(256));
  }

  static String _uuidV4() {
    final bytes = _randomBytes(16);
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}
