import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

/// Renderer común para las respuestas de GISAM.
/// Convierte Markdown en formato visual y limpia delimitadores LaTeX básicos
/// para que nunca aparezcan comandos como \\times o delimitadores $...$.
class GisamResponse extends StatelessWidget {
  final String data;
  final Color color;
  final bool selectable;

  const GisamResponse({
    super.key,
    required this.data,
    required this.color,
    this.selectable = true,
  });

  static String normalize(String source) {
    var value = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    // Unificar delimitadores matemáticos de bloque e inline.
    value = value.replaceAllMapped(
      RegExp(r'\\\[([\s\S]*?)\\\]'),
      (m) => '\n\n${m[1]}\n\n',
    );
    value = value.replaceAllMapped(
      RegExp(r'\\\(([\s\S]*?)\\\)'),
      (m) => m[1] ?? '',
    );
    value = value.replaceAll(r'$$', '');
    value = value.replaceAllMapped(
      RegExp(r'(?<!\\)\$([^$\n]+)\$'),
      (m) => m[1] ?? '',
    );

    const commands = <String, String>{
      r'\times': '×',
      r'\cdot': '·',
      r'\div': '÷',
      r'\pm': '±',
      r'\leq': '≤',
      r'\le': '≤',
      r'\geq': '≥',
      r'\ge': '≥',
      r'\neq': '≠',
      r'\approx': '≈',
      r'\pi': 'π',
      r'\infty': '∞',
      r'\rightarrow': '→',
      r'\to': '→',
      r'\sqrt': '√',
      r'\%': '%',
      r'\,': ' ',
      r'\;': ' ',
      r'\!': '',
      r'\left': '',
      r'\right': '',
    };
    for (final entry in commands.entries) {
      value = value.replaceAll(entry.key, entry.value);
    }

    value = value.replaceAllMapped(
      RegExp(r'\\frac\{([^{}]+)\}\{([^{}]+)\}'),
      (m) => '(${m[1]}) / (${m[2]})',
    );
    value = value.replaceAllMapped(
      RegExp(r'\\sqrt\{([^{}]+)\}'),
      (m) => '√(${m[1]})',
    );
    value = value.replaceAllMapped(
      RegExp(r'\\text\{([^{}]*)\}'),
      (m) => m[1] ?? '',
    );
    value = value.replaceAllMapped(
        RegExp(r'\\(?:mathrm|mathbf|mathit)\{([^{}]*)\}'),
        (m) => m.group(1) ?? '');
    value = value.replaceAll(RegExp(r'\\[a-zA-Z]+'), '');
    value = value.replaceAll(RegExp(r'\\([{}])'), r'$1');

    // Evitar demasiadas líneas vacías sin tocar los bloques de código.
    value = value.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final normalized = normalize(data);
    return MarkdownBody(
      data: normalized,
      selectable: selectable,
      shrinkWrap: true,
      styleSheet: MarkdownStyleSheet(
        p: theme.textTheme.bodyMedium?.copyWith(color: color, height: 1.48),
        h1: theme.textTheme.titleLarge
            ?.copyWith(color: color, fontWeight: FontWeight.w800, height: 1.25),
        h2: theme.textTheme.titleMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w800, height: 1.25),
        h3: theme.textTheme.titleSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700, height: 1.25),
        strong: TextStyle(color: color, fontWeight: FontWeight.w800),
        em: TextStyle(color: color, fontStyle: FontStyle.italic),
        listBullet: TextStyle(color: color, height: 1.45),
        blockquote:
            TextStyle(color: color.withValues(alpha: .88), height: 1.45),
        code: TextStyle(
          color: color,
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
          fontFamily: 'monospace',
          fontSize: 12.5,
        ),
        codeblockDecoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(top: BorderSide(color: color.withValues(alpha: .18))),
        ),
        blockSpacing: 9,
        listIndent: 20,
        blockquotePadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
    );
  }
}
