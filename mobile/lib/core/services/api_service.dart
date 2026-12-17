import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'GISAM API $statusCode: $message';
}

class ApiService {
  static const _requestTimeout = Duration(seconds: 20);
  static const _chatTimeout = Duration(seconds: 90);
  static const _tokenKey = 'gisam_access_token';
  static const _userKey = 'gisam_session_user';
  // Android emulator -> 10.0.2.2
  // Teléfono físico -> IP LAN del PC que ejecuta FastAPI.
  static const String baseUrl = String.fromEnvironment(
    'GISAM_API_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  final FlutterSecureStorage _secureStorage;

  ApiService({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  Future<Map<String, String>> _authorizedHeaders() async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = await _secureStorage.read(key: _tokenKey);
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<Map<String, dynamic>> registerAccount({
    required String displayName,
    required String email,
    required String password,
  }) {
    return _authenticate(
      '/auth/register',
      {
        'display_name': displayName,
        'email': email,
        'password': password,
      },
    );
  }

  Future<Map<String, dynamic>> loginAccount({
    required String email,
    required String password,
  }) {
    return _authenticate(
      '/auth/login',
      {'email': email, 'password': password},
    );
  }

  Future<Map<String, dynamic>> loginWithGoogle(String idToken) {
    return _authenticate('/auth/google', {'id_token': idToken});
  }

  Future<void> verifyLegacyCredentials({
    required String email,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/auth/legacy/verify'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email.trim(), 'password': password}),
        )
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<Map<String, dynamic>> loginWithFirebase({
    required String idToken,
    String? displayName,
    String? legacyPassword,
  }) {
    return _authenticate('/auth/firebase/session', {
      'id_token': idToken,
      if (displayName != null && displayName.trim().isNotEmpty)
        'display_name': displayName.trim(),
      if (legacyPassword != null && legacyPassword.isNotEmpty)
        'legacy_password': legacyPassword,
    });
  }

  Future<Map<String, dynamic>?> restoreSessionUser() async {
    final token = await _secureStorage.read(key: _tokenKey);
    final encodedUser = await _secureStorage.read(key: _userKey);
    if (token == null && encodedUser == null) return null;
    if (token == null || token.isEmpty || encodedUser == null) {
      await clearSession();
      throw const FormatException('La sesión guardada está incompleta.');
    }
    dynamic user;
    try {
      user = jsonDecode(encodedUser);
    } on FormatException {
      await clearSession();
      rethrow;
    }
    if (user is! Map<String, dynamic>) {
      await clearSession();
      throw const FormatException('El usuario guardado no es válido.');
    }
    return user;
  }

  Future<void> clearSession() async {
    await _secureStorage.delete(key: _tokenKey);
    await _secureStorage.delete(key: _userKey);
  }

  Future<Map<String, dynamic>> _authenticate(
    String path,
    Map<String, String> body,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl$path'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final token = data['access_token'];
    final user = data['user'];
    if (token is! String || token.isEmpty || user is! Map<String, dynamic>) {
      throw const FormatException(
        'La respuesta de autenticación no es válida.',
      );
    }
    await _secureStorage.write(key: _tokenKey, value: token);
    await _secureStorage.write(key: _userKey, value: jsonEncode(user));
    return user;
  }

  Future<Map<String, dynamic>> getProfile(String userId) async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/profile/$userId'),
          headers: await _authorizedHeaders(),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> analyzeEmotion(
    String imageBase64, {
    required String sessionId,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/vision/emotion'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({
            'image_base64': imageBase64,
            'session_id': sessionId,
          }),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> sendMessage(
    String userId,
    String message, {
    String? emotion,
    double emotionConfidence = 0.0,
    String? conversationId,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/chat'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({
            'user_id': userId,
            'message': message,
            if (emotion != null) 'emotion': emotion,
            'emotion_confidence': emotionConfidence,
            if (conversationId != null) 'conversation_id': conversationId,
          }),
        )
        .timeout(_chatTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> sendMessageStream(
    String userId,
    String message, {
    String? emotion,
    double emotionConfidence = 0.0,
    String? conversationId,
    required void Function(String chunk) onChunk,
  }) async {
    final client = http.Client();
    try {
      final request = http.Request('POST', Uri.parse('$baseUrl/chat/stream'));
      request.headers.addAll(await _authorizedHeaders());
      request.body = jsonEncode({
        'user_id': userId,
        'message': message,
        if (emotion != null) 'emotion': emotion,
        'emotion_confidence': emotionConfidence,
        if (conversationId != null) 'conversation_id': conversationId,
      });
      final response = await client.send(request).timeout(_chatTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final body = await response.stream.bytesToString();
        throw ApiException(response.statusCode, body);
      }

      Map<String, dynamic>? completed;
      await for (final line in response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .timeout(_chatTimeout)) {
        if (!line.startsWith('data:')) continue;
        final raw = line.substring(5).trim();
        if (raw.isEmpty) continue;
        final event = jsonDecode(raw) as Map<String, dynamic>;
        switch (event['type']) {
          case 'delta':
            final chunk = event['text'];
            if (chunk is String && chunk.isNotEmpty) onChunk(chunk);
            break;
          case 'done':
            completed = event;
            break;
          case 'error':
            throw StateError(
                event['message']?.toString() ?? 'Falló el streaming de GISAM.');
        }
      }
      if (completed == null) {
        throw const FormatException(
            'El servidor cerró el flujo sin confirmar el guardado.');
      }
      return completed;
    } finally {
      client.close();
    }
  }

  Future<List<Map<String, dynamic>>> getChatConversations() async {
    final response = await http
        .get(Uri.parse('$baseUrl/chat/conversations'),
            headers: await _authorizedHeaders())
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> getChatConversation(
      String conversationId) async {
    final response = await http
        .get(Uri.parse('$baseUrl/chat/conversations/$conversationId'),
            headers: await _authorizedHeaders())
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final conversation = data['conversation'];
    if (conversation is! Map<String, dynamic>) {
      throw const FormatException('La conversación recibida no es válida.');
    }
    return conversation;
  }

  Future<void> deleteChatConversation(String conversationId) async {
    final response = await http
        .delete(Uri.parse('$baseUrl/chat/conversations/$conversationId'),
            headers: await _authorizedHeaders())
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<Map<String, dynamic>> completeMission(
    String userId,
    String missionId,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/missions/complete'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'user_id': userId, 'mission_id': missionId}),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, String>> createFriendInvite() async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/friends/invite'),
          headers: await _authorizedHeaders(),
        )
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final token = data['token'];
    final uuid = data['uuid'];
    if (token is! String || token.isEmpty || uuid is! String || uuid.isEmpty) {
      throw const FormatException(
        'El servidor no devolvió una invitación GISAM con UUID válido.',
      );
    }
    return {
      'token': token,
      'uuid': uuid,
      'expires_in': (data['expires_in'] ?? 300).toString(),
    };
  }

  Future<void> acceptFriendInvite(String token) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/friends/invite/accept'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'token': token}),
        )
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<void> linkFriend(String userId, String friendId) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/friends/link'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'user_id': userId, 'friend_id': friendId}),
        )
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<List<dynamic>> getFriends(String userId) async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/friends/$userId'),
          headers: await _authorizedHeaders(),
        )
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['friends'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>?> getDiaryKeyring() async {
    final response = await http
        .get(Uri.parse('$baseUrl/diary/keyring'),
            headers: await _authorizedHeaders())
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['keyring'] as Map<String, dynamic>?;
  }

  Future<void> createDiaryKeyring(Map<String, dynamic> keyring) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/diary/keyring'),
          headers: await _authorizedHeaders(),
          body: jsonEncode(keyring),
        )
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<void> updateDiaryKeyring(Map<String, dynamic> keyring) async {
    final response = await http
        .put(
          Uri.parse('$baseUrl/diary/keyring'),
          headers: await _authorizedHeaders(),
          body: jsonEncode(keyring),
        )
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<List<Map<String, dynamic>>> getDiaryEntries({int limit = 200}) async {
    final boundedLimit = limit.clamp(1, 200);
    final response = await http
        .get(Uri.parse('$baseUrl/diary/entries?limit=$boundedLimit'),
            headers: await _authorizedHeaders())
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<void> createDiaryEntry(Map<String, dynamic> entry) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/diary/entries'),
          headers: await _authorizedHeaders(),
          body: jsonEncode(entry),
        )
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<void> deleteDiaryEntry(String entryId) async {
    final response = await http
        .delete(
          Uri.parse('$baseUrl/diary/entries/$entryId'),
          headers: await _authorizedHeaders(),
        )
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<Map<String, dynamic>> getHealth() async {
    final response =
        await http.get(Uri.parse('$baseUrl/health')).timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> sendFeedback(String userId, bool useful) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/feedback'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'user_id': userId, 'useful': useful}),
        )
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<Map<String, dynamic>> getEconomy() async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/economy'),
          headers: await _authorizedHeaders(),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> importLegacyEconomy(
    Map<String, dynamic> state,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/economy/legacy-import'),
          headers: await _authorizedHeaders(),
          body: jsonEncode(state),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> performEconomyAction(
    String action, {
    Map<String, dynamic> payload = const {},
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/economy/action'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'action': action, 'payload': payload}),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> adminGrantEconomyCoins(int amount) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/admin/economy/grant'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'amount': amount}),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> adminSetFreePurchases(bool enabled) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/admin/economy/free-purchases'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'enabled': enabled}),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getAdminUsers() async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/admin/users'),
          headers: await _authorizedHeaders(),
        )
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['users'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<void> deleteAdminUser(String userId) async {
    final response = await http
        .delete(
          Uri.parse('$baseUrl/admin/users/$userId'),
          headers: await _authorizedHeaders(),
        )
        .timeout(_requestTimeout);
    _check(response);
  }

  Future<Map<String, dynamic>> adminSetOwnProgress({
    required int level,
    required int xp,
  }) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/admin/me/progress'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'level': level, 'xp': xp}),
        )
        .timeout(_requestTimeout);
    _check(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateAdminUserRole(
    String userId,
    String role,
  ) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/admin/users/$userId/role'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'role': role}),
        )
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final user = data['user'];
    if (user is! Map<String, dynamic>) {
      throw const FormatException(
          'La respuesta del cambio de rol no es válida.');
    }
    return user;
  }

  void _check(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      // Preserve the status code so session recovery can distinguish an
      // invalid/expired credential from connectivity or server failures.
      throw ApiException(response.statusCode, response.body);
    }
  }
}
