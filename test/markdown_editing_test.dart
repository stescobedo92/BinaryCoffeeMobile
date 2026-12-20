import 'package:binary_coffee_mobile/src/content/markdown_editing.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TextEditingValue value(String text, int start, [int? end]) =>
      TextEditingValue(
        text: text,
        selection: TextSelection(baseOffset: start, extentOffset: end ?? start),
      );

  test('marks the selected words', () {
    final result = wrapSelection(value('hola mundo', 5, 10), '**', '**');
    expect(result.text, 'hola **mundo**');
    expect(result.selection.textInside(result.text), 'mundo');
  });

  test('without selection leaves a text to replace', () {
    final result = wrapSelection(
      value('ver ', 4),
      '[',
      '](https://)',
      placeholder: 'enlace',
    );
    expect(result.text, 'ver [enlace](https://)');
    expect(result.selection.textInside(result.text), 'enlace');
  });

  test('works in a field that was never focused', () {
    final result = wrapSelection(
      const TextEditingValue(text: 'hola'),
      '`',
      '`',
      placeholder: 'x',
    );
    expect(result.text, 'hola`x`');
  });

  test('lists toggle on every selected line', () {
    final list = togglePrefix(value('uno\ndos\ntres', 1, 6), '- ');
    expect(list.text, '- uno\n- dos\ntres');
    final back = togglePrefix(value(list.text, 0, 8), '- ');
    expect(back.text, 'uno\ndos\ntres');
  });

  test('a block goes on its own lines', () {
    expect(insertBlock(value('hola', 4), '![](u)').text, 'hola\n\n![](u)\n\n');
    expect(insertBlock(value('', 0), '![](u)').text, '![](u)\n\n');
  });
}
