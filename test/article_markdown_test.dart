import 'package:binary_coffee_mobile/src/content/article_markdown.dart';
import 'package:binary_coffee_mobile/src/content/code_language.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('links', () {
    test('to other articles open inside the app', () {
      for (final href in [
        'https://binarycoffee.dev/post/hola-mundoabcde',
        'https://www.binarycoffee.dev/post/hola-mundoabcde?x=1',
        'https://binary-coffee.dev/post/hola-mundoabcde#fin',
        '/post/hola-mundoabcde',
      ]) {
        expect(
          resolveLink(href),
          const ArticleLink('hola-mundoabcde'),
          reason: href,
        );
      }
    });

    test('to the web open outside, even without a scheme', () {
      expect(
        resolveLink('https://dart.dev/a?b=c'),
        ExternalLink(Uri.parse('https://dart.dev/a?b=c')),
      );
      expect(
        resolveLink('newsapi.org'),
        ExternalLink(Uri.parse('https://newsapi.org')),
      );
      expect(
        resolveLink('mailto:hola@example.com'),
        ExternalLink(Uri.parse('mailto:hola@example.com')),
      );
    });

    test('to a section scroll the article', () {
      expect(
        resolveLink('#instalaci%C3%B3n'),
        const SectionLink('instalación'),
      );
    });

    test('with unsafe or meaningless targets do nothing', () {
      for (final href in [
        null,
        '',
        'javascript:alert(1)',
        'file:///etc/passwd',
        'some,',
      ]) {
        expect(resolveLink(href), isNull, reason: '$href');
      }
    });
  });

  test('embedded videos and podcasts become links', () {
    final markdown = prepareMarkdown(
      'Antes\n'
      '<iframe width="560" src="https://www.youtube.com/embed/W36ziZSMCw0?start=9"'
      ' title="x"></iframe>\n'
      '<iframe src="https://anchor.fm/espaciobinario/embed/episodes/Uno-eh40vc">'
      '</iframe>\nDespues',
    );

    expect(markdown, contains('(https://www.youtube.com/watch?v=W36ziZSMCw0)'));
    expect(
      markdown,
      contains('(https://anchor.fm/espaciobinario/episodes/Uno-eh40vc)'),
    );
    expect(markdown, isNot(contains('<iframe')));
  });

  test('iframes shown as code stay as they are', () {
    const source = '```\n<iframe src="https://a.b/embed/x"></iframe>\n```';
    expect(prepareMarkdown(source), source);
  });

  test('outline lists the headings and skips comments inside code', () {
    final outline = outlineOf(
      '# Uno\n\ntexto\n\n```\n# no es un titulo\n```\n\n'
      '## Dos con `code`\n\n### Instalación rápida',
    );

    expect(outline.map((h) => (h.level, h.title)), [
      (1, 'Uno'),
      (2, 'Dos con code'),
      (3, 'Instalación rápida'),
    ]);
    expect(outline.last.slug, 'instalación-rápida');
  });

  test('plain text drops the Markdown marks and keeps the words', () {
    expect(
      plainText(
        '## Hola\n\nUsa **Docker** con [Nexus](https://x.y) y `run`.\n\n'
        '![foto](https://x.y/a.png)\n\n```\ndocker ps\n```',
      ),
      'Hola Usa Docker con Nexus y run. docker ps',
    );
  });

  group('speech', () {
    test('reads the text in sentences and skips the code', () {
      expect(
        speechChunks(
          '# Titulo\n\nPrimera frase. Segunda frase con `npm`.\n\n'
          '```\nconst x = 1;\n```\n\n- Punto uno\n- Punto dos',
        ),
        [
          'Titulo',
          'Primera frase.',
          'Segunda frase con npm.',
          'Punto uno',
          'Punto dos',
        ],
      );
    });

    test('splits very long sentences so every engine accepts them', () {
      final chunks = speechChunks('palabra ' * 200);
      expect(chunks.length, greaterThan(1));
      expect(chunks.every((chunk) => chunk.length <= 400), isTrue);
      expect(chunks.join(' '), ('palabra ' * 200).trim());
    });
  });

  group('code language', () {
    test('uses the one the author wrote', () {
      expect(detectLanguage('x = 1', declared: 'js'), 'javascript');
      expect(detectLanguage('x = 1', declared: 'C#'), 'csharp');
    });

    test('is guessed when the block does not say it', () {
      expect(
        detectLanguage(
          'import os\n\ndef main():\n    for x in range(3):\n'
          '        print(f"hola {x}")\n',
        ),
        'python',
      );
      expect(
        detectLanguage('FROM node:18\nWORKDIR /app\nCOPY . .\nRUN npm ci'),
        'dockerfile',
      );
      expect(
        detectLanguage(
          'SELECT id, name FROM users WHERE age > 18 ORDER BY name;',
        ),
        'sql',
      );
    });

    test('follows the subject of the article', () {
      const code =
          'function mulVector(p1, p2) {\n'
          '  return p1.x * p2.x + p1.y * p2.y;\n}';
      expect(
        detectLanguage(code, tags: ['javascript']),
        anyOf('javascript', 'typescript'),
      );
      expect(
        detectLanguage(
          'from django import forms\n\nclass SongForm(forms.ModelForm):\n'
          '    class Meta:\n        model = Song',
          tags: ['django', 'python'],
        ),
        'python',
      );
    });

    test('recognises commands, not only prompts', () {
      for (final code in [
        r'$ npm install',
        '# instalar dependencias\nnpm install -D tailwindcss',
        './setup-ogre.sh v13.1.1',
        'export PATH=/usr/bin',
      ]) {
        expect(detectLanguage(code), 'bash', reason: code);
      }
      expect(
        detectLanguage('export const a = () => 1;', tags: ['react']),
        isNot('bash'),
      );
    });

    test('stays unknown for plain output', () {
      expect(detectLanguage('hola mundo'), isNull);
      expect(detectLanguage('x', declared: 'no-existe'), isNull);
    });
  });

  group('translation', () {
    Future<String> upper(String text) async => text.toUpperCase();

    test('keeps code, links and the structure of the document', () async {
      final result = await translateMarkdown(
        '## Hola mundo\n\nUsa `npm i` y [la guia](https://a.b/c).\n\n'
        '- uno\n- **dos**\n\n```bash\nnpm run build\n```\n\n'
        '![foto](https://a.b/x.png)\n',
        upper,
      );

      expect(
        result,
        '## HOLA MUNDO\n\nUSA `npm i` Y [LA GUIA](https://a.b/c).\n\n'
        '- UNO\n- **DOS**\n\n```bash\nnpm run build\n```\n\n'
        '![foto](https://a.b/x.png)\n',
      );
    });

    test(
      'translates whole sentences, not the pieces around the code',
      () async {
        final asked = <String>[];
        final result = await translateMarkdown(
          'Para instalar usa `npm i` y lee [la guia](https://a.b/c).',
          (text) async {
            asked.add(text);
            return 'To install use __0__ and read {1} the guide {2}.';
          },
        );

        expect(asked, ['Para instalar usa __0__ y lee {1}la guia{2}.']);
        expect(
          result,
          'To install use `npm i` and read [the guide](https://a.b/c).',
        );
      },
    );

    test('goes piece by piece when the translator loses a mark', () async {
      final result = await translateMarkdown(
        'Usa `npm i` **siempre**',
        (text) async => text.contains('__0__') ? 'Use it' : text.toUpperCase(),
      );
      expect(result, 'USA `npm i` **SIEMPRE**');
    });

    test('does not ask to translate a line without words', () async {
      final result = await translateMarkdown(
        '![foto](https://a.b/x.png) `x`\n\n---\n\n1. `y`',
        (text) => throw StateError('asked for "$text"'),
      );
      expect(result, '![foto](https://a.b/x.png) `x`\n\n---\n\n1. `y`');
    });

    test('tells Spanish from English', () {
      expect(
        guessLanguage('Este es un articulo que explica como usar los hooks'),
        'es',
      );
      expect(
        guessLanguage('This is the article that explains how to use the hooks'),
        'en',
      );
    });
  });
}
