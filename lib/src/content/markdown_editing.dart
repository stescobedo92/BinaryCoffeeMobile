import 'package:flutter/services.dart';

/// Surrounds the selection, for example with `**`. Without selection it
/// writes [placeholder] and leaves it selected, ready to be replaced.
TextEditingValue wrapSelection(
  TextEditingValue value,
  String before,
  String after, {
  String placeholder = '',
}) {
  final selection = _validSelection(value);
  final inside = selection.textInside(value.text);
  final content = inside.isEmpty ? placeholder : inside;
  return TextEditingValue(
    text:
        '${selection.textBefore(value.text)}$before$content$after'
        '${selection.textAfter(value.text)}',
    selection: TextSelection(
      baseOffset: selection.start + before.length,
      extentOffset: selection.start + before.length + content.length,
    ),
  );
}

/// Adds [prefix] to each selected line, or removes it when all have it.
TextEditingValue togglePrefix(TextEditingValue value, String prefix) {
  final selection = _validSelection(value);
  final text = value.text;
  final start = selection.start == 0
      ? 0
      : text.lastIndexOf('\n', selection.start - 1) + 1;
  final next = text.indexOf('\n', selection.end);
  final end = next < 0 ? text.length : next;
  final lines = text.substring(start, end).split('\n');
  final remove = lines.every((line) => line.startsWith(prefix));
  final changed = [
    for (final line in lines)
      remove ? line.substring(prefix.length) : '$prefix$line',
  ].join('\n');
  return TextEditingValue(
    text: text.replaceRange(start, end, changed),
    selection: TextSelection.collapsed(offset: start + changed.length),
  );
}

/// Inserts a block on its own lines at the cursor.
TextEditingValue insertBlock(TextEditingValue value, String block) {
  final selection = _validSelection(value);
  final before = selection.textBefore(value.text);
  final after = selection.textAfter(value.text);
  final start = before.isEmpty || before.endsWith('\n\n')
      ? ''
      : before.endsWith('\n')
      ? '\n'
      : '\n\n';
  final end = after.startsWith('\n') ? '\n' : '\n\n';
  final text = '$before$start$block$end';
  return TextEditingValue(
    text: '$text$after',
    selection: TextSelection.collapsed(offset: text.length),
  );
}

/// A field that never had the focus has no selection: write at the end.
TextSelection _validSelection(TextEditingValue value) => value.selection.isValid
    ? value.selection
    : TextSelection.collapsed(offset: value.text.length);
