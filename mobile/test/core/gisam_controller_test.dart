import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gisam_app/core/gisam_controller.dart';
import 'package:gisam_app/core/services/api_service.dart';

void main() {
  test('chat response remains available when profile sync fails', () async {
    final controller = GisamController(api: _ChatApiWithOfflineProfile())
      ..userId = 'signed-in-user';

    final result = await controller.chat('Necesito hablar');

    expect(result['response'], 'Estoy aquí para escucharte.');
    expect(
        result['persistence_warning'], contains('No se actualizó el perfil'));
  });

  test('an in-flight chat credits the account that sent it after account switch',
      () async {
    final api = _DelayedChatApi();
    final controller = GisamController(api: api)..userId = 'user-one';

    final response = controller.chat('Hola');
    controller.userId = 'user-two';
    api.response.complete({'response': 'Respuesta'});

    expect((await response)['response'], 'Respuesta');
    expect(api.completedMissionUsers, ['user-one']);
    expect(api.profileRequestCount, 0);
  });
}

class _ChatApiWithOfflineProfile extends ApiService {
  @override
  Future<Map<String, dynamic>> sendMessage(
    String userId,
    String message, {
    String? emotion,
    double emotionConfidence = 0.0,
    String? conversationId,
  }) async {
    return {'response': 'Estoy aquí para escucharte.'};
  }

  @override
  Future<Map<String, dynamic>> getProfile(String userId) async {
    throw StateError('servidor de perfil no disponible');
  }
}

class _DelayedChatApi extends ApiService {
  final response = Completer<Map<String, dynamic>>();
  final completedMissionUsers = <String>[];
  var profileRequestCount = 0;

  @override
  Future<Map<String, dynamic>> sendMessage(
    String userId,
    String message, {
    String? emotion,
    double emotionConfidence = 0.0,
    String? conversationId,
  }) => response.future;

  @override
  Future<Map<String, dynamic>> completeMission(
    String userId,
    String missionId,
  ) async {
    completedMissionUsers.add(userId);
    return {};
  }

  @override
  Future<Map<String, dynamic>> getProfile(String userId) async {
    profileRequestCount++;
    return {};
  }
}
