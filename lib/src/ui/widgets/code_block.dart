import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:re_highlight/re_highlight.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';

import '../../content/code_language.dart';
import '../app_text.dart';

/// Code of an article: coloured, scrollable sideways and easy to copy.
class CodeBlock extends StatefulWidget {
  const CodeBlock({
    super.key,
    required this.code,
    this.declaredLanguage,
    this.tags = const [],
    this.fontSize = 13,
  });

  final String code;
  final String? declaredLanguage;
  final List<String> tags;
  final double fontSize;

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  final _scroll = ScrollController();
  Timer? _restoreIcon;
  bool _copied = false;
  String? _language;
  TextSpan? _span;
  Brightness? _spanBrightness;

  @override
  void initState() {
    super.initState();
    _detect();
  }

  @override
  void didUpdateWidget(CodeBlock old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code ||
        old.declaredLanguage != widget.declaredLanguage) {
      _detect();
    }
  }

  @override
  void dispose() {
    _restoreIcon?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _detect() {
    _language = detectLanguage(
      widget.code,
      declared: widget.declaredLanguage,
      tags: widget.tags,
    );
    _span = null;
  }

  TextSpan _colored(Brightness brightness) {
    final cached = _span;
    if (cached != null && _spanBrightness == brightness) return cached;
    final language = _language;
    _spanBrightness = brightness;
    if (language == null) return _span = TextSpan(text: widget.code);
    final renderer = TextSpanRenderer(
      null,
      brightness == Brightness.dark ? atomOneDarkTheme : atomOneLightTheme,
    );
    codeHighlight
        .highlight(code: widget.code, language: language)
        .render(renderer);
    return _span = renderer.span ?? TextSpan(text: widget.code);
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    _restoreIcon?.cancel();
    _restoreIcon = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final text = context.text;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0D1418) : const Color(0xFFF4F7F6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.dividerColor.withValues(alpha: .3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12, right: 2),
            child: Row(
              children: [
                Text(
                  _language ?? '',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: _copied ? text.copied : text.copyCode,
                  iconSize: 16,
                  onPressed: _copy,
                  icon: Icon(
                    _copied ? Icons.check_rounded : Icons.copy_rounded,
                  ),
                ),
              ],
            ),
          ),
          Scrollbar(
            controller: _scroll,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
              child: Text.rich(
                _colored(theme.brightness),
                softWrap: false,
                style: TextStyle(
                  fontFamily: 'FiraCode',
                  fontSize: widget.fontSize,
                  height: 1.45,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
