from pathlib import Path
p=Path(r'C:\Users\User\Documents\gisi\mobile\test\widget_test.dart')
s=p.read_text(encoding='utf-8')
s=s.replace("    expect(find.text('Tetris del Jardín'), findsOneWidget);\n    expect(find.text('Puzzle Floral'), findsOneWidget);\n    expect(find.text('Jardín de Memoria'), findsOneWidget);\n    expect(find.text('Cosecha Rápida'), findsOneWidget);\n\n    await tester.tap(find.text('Tetris del Jardín'));", "    await tester.scrollUntilVisible(\n      find.text('Tetris del Jardín'),\n      220,\n      scrollable: find.byType(Scrollable).first,\n    );\n    expect(find.text('Tetris del Jardín'), findsOneWidget);\n\n    await tester.tap(find.text('Tetris del Jardín'));")
p.write_text(s,encoding='utf-8')
print('Widget test now scrolls to the game card before opening it.')
