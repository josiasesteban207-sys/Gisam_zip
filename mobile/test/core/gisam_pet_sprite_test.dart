import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gisam_app/core/gisam_pet_sprite.dart';
import 'package:gisam_app/core/services/gisam_economy.dart';

void main() {
  testWidgets('All vector companions render as original garden pets',
      (tester) async {
    for (final pet in GisamEconomy.pets.where((pet) => pet.isVectorPet)) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: GisamPetSprite(
                pet: pet,
                size: 160,
                action: GisamPetAction.idle,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.descendant(
          of: find.byType(GisamPetSprite),
          matching: find.byType(CustomPaint),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('${pet.name}, ${pet.personality}'),
          findsOneWidget);
    }
  });

  testWidgets('vector companions accept play and eating actions',
      (tester) async {
    final bunny = GisamEconomy.pets.firstWhere((pet) => pet.id == 'bunny');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GisamPetSprite(
            pet: bunny,
            size: 120,
            action: GisamPetAction.play,
            actionRevision: 1,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      find.descendant(
        of: find.byType(GisamPetSprite),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );
  });
}
