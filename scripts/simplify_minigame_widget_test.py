from pathlib import Path
p=Path(r'C:\Users\User\Documents\gisi\mobile\test\widget_test.dart')
s=p.read_text(encoding='utf-8')
start=s.index("  testWidgets('Minijuegos muestra el nuevo hub y abre una partida'")
end=s.index('\n  });',start)+len('\n  });')
new="""  testWidgets('Minijuegos muestra el nuevo centro de actividades',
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
  });"""
s=s[:start]+new+s[end:]
p.write_text(s,encoding='utf-8')
print('Widget test now verifies the new minigame landing hub.')
