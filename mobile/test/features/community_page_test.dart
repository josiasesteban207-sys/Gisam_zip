import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gisam_app/features/community/community_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('El muro local separa las publicaciones por cuenta',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      // The old unscoped key is deliberately not surfaced to any account.
      'gisam_community_posts_v1': jsonEncode([
        {
          'id': 'legacy',
          'message': 'Publicación antigua sin propietario',
          'mood': 'Tranquilo',
          'createdAt': DateTime.now().toIso8601String(),
          'likes': 0,
          'liked': false,
        }
      ]),
      'gisam_community_posts_v2_account_a': jsonEncode([
        {
          'id': 'a1',
          'message': 'Mensaje privado A',
          'mood': 'Tranquilo',
          'createdAt': DateTime.now().toIso8601String(),
          'likes': 0,
          'liked': false,
        }
      ]),
      'gisam_community_posts_v2_account_b': jsonEncode([
        {
          'id': 'b1',
          'message': 'Mensaje privado B',
          'mood': 'Feliz',
          'createdAt': DateTime.now().toIso8601String(),
          'likes': 0,
          'liked': false,
        }
      ]),
    });
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('gisam_community_posts_v2_account_a'), isNotNull);
    expect(prefs.getString('gisam_community_posts_v1'), isNotNull);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body:
              CommunityPage(key: ValueKey('account_a'), accountId: 'account_a'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Mensaje privado A'),
      250,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Mensaje privado A'), findsOneWidget);
    expect(find.text('Mensaje privado B'), findsNothing);
    expect(find.text('Publicación antigua sin propietario'), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body:
              CommunityPage(key: ValueKey('account_b'), accountId: 'account_b'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Mensaje privado B'),
      250,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Mensaje privado B'), findsOneWidget);
    expect(find.text('Mensaje privado A'), findsNothing);
  });

  testWidgets('Una publicación nueva se guarda bajo la cuenta activa',
      (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body:
              CommunityPage(key: ValueKey('account_a'), accountId: 'account_a'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Nota privada de prueba');
    await tester.ensureVisible(find.text('Guardar mi momento'));
    await tester.tap(find.text('Guardar mi momento'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final accountA = prefs.getString('gisam_community_posts_v2_account_a');
    final accountB = prefs.getString('gisam_community_posts_v2_account_b');

    expect(accountA, isNotNull);
    expect(accountA, contains('Nota privada de prueba'));
    expect(accountB, isNull);
  });
}
