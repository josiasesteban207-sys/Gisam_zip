import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gisam_app/core/backgrounds.dart';
import 'package:gisam_app/core/gisam_controller.dart';
import 'package:gisam_app/core/gisam_pet_sprite.dart';
import 'package:gisam_app/core/models/gisam_models.dart';
import 'package:gisam_app/core/services/gisam_economy.dart';
import 'package:gisam_app/features/chatbot/chatbot_page.dart';
import 'package:gisam_app/features/game/game_page.dart';
import 'package:gisam_app/features/home/home_page.dart';
import 'package:gisam_app/features/home/spirit_tree.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('GISAM progress calculates a bounded percentage', () {
    const progress = GisamProgress(xp: 250, xpRequired: 1000);
    expect(progress.progress, 0.25);
  });

  test('El bonsái conserva sus cuatro etapas de crecimiento', () {
    expect(TreeGrowthStage.forLevel(1).name, 'Semilla');
    expect(TreeGrowthStage.forLevel(3).name, 'Brote');
    expect(TreeGrowthStage.forLevel(6).name, 'Bonsái joven');
    expect(TreeGrowthStage.forLevel(10).name, 'Bonsái florecido');
  });

  testWidgets('El árbol animado muestra su etapa y aliento al tocarlo',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SpiritTree()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SpiritTree), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SpiritTree),
        matching: find.byType(CustomPaint),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(SpiritTree));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Un mensaje para ti'), findsOneWidget);
    expect(
        find.text('Cada pequeño paso también te acerca a donde quieres estar.'),
        findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('Las rutas de fondo aceptan variaciones de mayúsculas y espacios', () {
    expect(
      GisamBackgrounds.normalize('  assets/themes/theme 7.jpg  '),
      'assets/themes/Theme 7.jpg',
    );

    expect(
      GisamBackgrounds.normalize('assets/themes/theme 8.jpg'),
      'assets/themes/Theme 8.jpg',
    );
  });

  test('Los assets de inicio y navegación están incluidos en el bundle',
      () async {
    const assetPaths = [
      'assets/themes/inicio/Arbol.png',
      'assets/themes/inicio/Logo-inicia.png',
      'assets/themes/inicio/Inicio.png',
      'assets/themes/tienda/tienda.png',
      'assets/themes/ajustes/Ajustes.jpg',
      'assets/themes/comunidad/Amigos.jpg',
      'assets/themes/ia/Chat-bot.jpg',
      'assets/themes/musica/Spotify.jpg',
      'assets/themes/perfil/Perfil.jpg',
      'assets/themes/pets/mascotas/Gato/idle/theme 1.png',
      'assets/themes/pets/mascotas/Gato/idle/theme 2.png',
      'assets/themes/pets/mascotas/Gato/Caminata/theme 1.png',
      'assets/themes/pets/mascotas/Gato/comer/theme 1.png',
      'assets/themes/pets/mascotas/Gato/baño/theme 1.png',
      'assets/themes/pets/mascotas/Gato/baño/theme 2.png',
      'assets/themes/pets/mascotas/Gato/baño/theme 3 .png',
    ];

    for (final assetPath in assetPaths) {
      await rootBundle.load(assetPath);
    }
  });

  testWidgets('Inicio muestra a la mascota incluso antes de adoptarla',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          controller: GisamController(),
          economy: GisamEconomy(),
        ),
      ),
    );

    await tester.scrollUntilVisible(
      find.text('Conoce a Michi'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Conoce a Michi'), findsOneWidget);
    expect(find.byType(GisamPetSprite), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('El catálogo incluye las mascotas disponibles y sus sprites', () async {
    expect(
      GisamEconomy.pets.map((pet) => pet.id),
      containsAll(['cat', 'bunny', 'bird', 'dog', 'dragon', 'snake']),
    );
    for (final frame in GisamEconomy.pets.expand((pet) => pet.idleFrames)) {
      await rootBundle.load(frame);
    }
  });

  testWidgets('GISAM IA guía a iniciar sesión antes de abrir el chat',
      (tester) async {
    final controller = GisamController()..userId = 'usuario_demo';
    var signInRequested = false;
    await tester.pumpWidget(
      MaterialApp(
        home: ChatbotPage(
          controller: controller,
          onSignIn: () async {
            signInRequested = true;
          },
        ),
      ),
    );

    expect(find.text('Iniciar sesión con Google'), findsOneWidget);
    await tester.tap(find.text('Iniciar sesión con Google'));
    await tester.pump();

    expect(signInRequested, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Minijuegos muestra el nuevo centro de actividades',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GamePage(economy: GisamEconomy()),
      ),
    );
    await tester.pump();

    expect(find.text('Minijuegos'), findsOneWidget);
    expect(find.text('Un jardín lleno de retos'), findsOneWidget);
    expect(find.text('Elige tu aventura'), findsOneWidget);
    expect(find.text('Juegos disponibles'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
