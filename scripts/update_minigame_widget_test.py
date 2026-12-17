from pathlib import Path
p=Path(r'C:\Users\User\Documents\gisi\mobile\test\widget_test.dart')
s=p.read_text(encoding='utf-8')
old="""  testWidgets('Minijuegos ofrece Tetris y puzzle con barra de progreso',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GamePage(economy: GisamEconomy()),
      ),
    );

    expect(find.text('Tetris'), findsOneWidget);
    expect(find.text('Puzzle'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
"""
new="""  testWidgets('Minijuegos muestra el nuevo hub y abre una partida',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GamePage(economy: GisamEconomy()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Un jardín lleno de retos'), findsOneWidget);
    expect(find.text('Tetris del Jardín'), findsOneWidget);
    expect(find.text('Puzzle Floral'), findsOneWidget);
    expect(find.text('Jardín de Memoria'), findsOneWidget);
    expect(find.text('Cosecha Rápida'), findsOneWidget);

    await tester.tap(find.text('Tetris del Jardín'));
    await tester.pumpAndSettle();
    expect(find.text('Empezar partida'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
"""
if old not in s: raise SystemExit('Original minigame widget test not found')
p.write_text(s.replace(old,new,1),encoding='utf-8')
print('Widget test updated and prior tests preserved.')
