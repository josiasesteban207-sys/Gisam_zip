import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gisam_app/core/gisam_controller.dart';
import 'package:gisam_app/core/services/api_service.dart';
import 'package:gisam_app/features/chatbot/chatbot_page.dart';

void main() {
  testWidgets('chat messages are cleared when the active user changes',
      (tester) async {
    final controller = GisamController(api: _SuccessfulChatApi())
      ..userId = 'user-one';

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, rebuild) => Scaffold(
            body: Column(
              children: [
                Expanded(child: ChatbotPage(controller: controller)),
                TextButton(
                  onPressed: () =>
                      rebuild(() => controller.userId = 'user-two'),
                  child: const Text('Cambiar de cuenta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'Mensaje privado uno');
    await tester.tap(find.byTooltip('Enviar mensaje'));
    await tester.pumpAndSettle();
    expect(find.text('Mensaje privado uno'), findsOneWidget);

    await tester.tap(find.text('Cambiar de cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Mensaje privado uno'), findsNothing);
    expect(find.text('Respuesta de prueba'), findsNothing);
  });
}

class _SuccessfulChatApi extends ApiService {
  @override
  Future<Map<String, dynamic>> sendMessage(
    String userId,
    String message, {
    String? emotion,
    double emotionConfidence = 0.0,
    String? conversationId,
  }) async =>
      {'response': 'Respuesta de prueba'};

  @override
  Future<Map<String, dynamic>> sendMessageStream(
    String userId,
    String message, {
    String? emotion,
    double emotionConfidence = 0.0,
    String? conversationId,
    required void Function(String chunk) onChunk,
  }) async {
    onChunk('Respuesta de prueba');
    return {
      'response': 'Respuesta de prueba',
      'conversation_id': 'test-conversation',
      'llm': {'model': 'test'},
    };
  }

  @override
  Future<Map<String, dynamic>> completeMission(
    String userId,
    String missionId,
  ) async =>
      {};

  @override
  Future<Map<String, dynamic>> getProfile(String userId) async => {
        'progress': <String, dynamic>{},
        'missions': <dynamic>[],
      };

  @override
  Future<List<dynamic>> getFriends(String userId) async => [];
}
