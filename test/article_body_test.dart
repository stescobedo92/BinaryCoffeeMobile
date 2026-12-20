import 'package:binary_coffee_mobile/src/content/article_markdown.dart';
import 'package:binary_coffee_mobile/src/ui/widgets/article_body.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    String markdown, {
    void Function(LinkTarget target)? onLink,
    List<GlobalKey>? headingKeys,
    List<String> highlights = const [],
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ArticleBody(
            markdown: markdown,
            onLink: onLink ?? (_) {},
            headingKeys: headingKeys ?? const [],
            highlights: highlights,
          ),
        ),
      ),
    ),
  );

  /// Spans of the whole article, with the style each one really shows.
  List<TextSpan> spans(WidgetTester tester) {
    final result = <TextSpan>[];
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) result.add(span);
        return true;
      });
    }
    return result;
  }

  testWidgets('a tapped link reports where it leads', (tester) async {
    final opened = <LinkTarget>[];
    await pump(
      tester,
      '[guia](https://binarycoffee.dev/post/instalar-docker)',
      onLink: opened.add,
    );

    await tester.tap(find.text('guia', findRichText: true));

    expect(opened, [const ArticleLink('instalar-docker')]);
  });

  testWidgets('a code block can be copied', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await pump(tester, 'Antes\n\n```\nnpm install\nnpm start\n```\n');

    expect(find.text('bash'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.copy_rounded));
    await tester.pump();

    expect(copied, 'npm install\nnpm start');
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byIcon(Icons.copy_rounded), findsOneWidget);
  });

  testWidgets('code is coloured by its syntax', (tester) async {
    await pump(tester, '```js\nconst name = "ana";\n```');
    Color? colorOf(String text) => spans(
      tester,
    ).firstWhere((span) => span.text!.contains(text)).style?.color;

    expect(colorOf('const'), isNot(colorOf('"ana"')));
  });

  testWidgets('every heading gets its own anchor, also after a rebuild', (
    tester,
  ) async {
    const markdown = '# Uno\n\ntexto\n\n## Dos\n\ntexto\n\n### Tres con `x`';
    final keys = [for (final _ in outlineOf(markdown)) GlobalKey()];
    await pump(tester, markdown, headingKeys: keys);
    await pump(tester, markdown, headingKeys: keys, highlights: ['texto']);

    expect(keys.every((key) => key.currentContext != null), isTrue);
    final tops = [
      for (final key in keys)
        (key.currentContext!.findRenderObject()! as RenderBox)
            .localToGlobal(Offset.zero)
            .dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    expect(find.text('Tres con x', findRichText: true), findsOneWidget);
  });

  testWidgets('images with an unsafe address are not loaded nor opened', (
    tester,
  ) async {
    await pump(
      tester,
      '![uno](intent://x#Intent;end)\n\n![dos](file:///etc/passwd)',
    );

    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.text('uno'), findsOneWidget);
    expect(
      tester.widgetList<InkWell>(find.byType(InkWell)).map((w) => w.onTap),
      everyElement(isNull),
    );
  });

  testWidgets('highlighted passages are marked in the text', (tester) async {
    await pump(
      tester,
      'Los contenedores son (muy) ligeros.',
      highlights: ['son (muy) ligeros'],
    );

    final marked = spans(
      tester,
    ).where((span) => span.style?.backgroundColor != null);
    expect(marked.map((span) => span.text), ['son (muy) ligeros']);
  });
}
