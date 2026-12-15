import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 앱은 한국어를 단어 단위로 줄바꿈하려고 글자 사이에 U+2060(줄바꿈 금지)을 넣는다.
/// 테스트는 그 문자를 빼고 비교한다.
String _plain(String? text) => (text ?? '').replaceAll('\u2060', '');

String? _textOf(Widget widget) => switch (widget) {
  Text(:final data, :final textSpan) => data ?? textSpan?.toPlainText(),
  EditableText(:final controller) => controller.text,
  _ => null,
};

Finder findText(String text, {bool skipOffstage = true}) =>
    find.byWidgetPredicate(
      (widget) {
        final value = _textOf(widget);
        return value != null && _plain(value) == text;
      },
      description: 'text "$text"',
      skipOffstage: skipOffstage,
    );

Finder findTextContaining(Pattern pattern, {bool skipOffstage = true}) =>
    find.byWidgetPredicate(
      (widget) {
        final value = _textOf(widget);
        return value != null && _plain(value).contains(pattern);
      },
      description: 'text containing $pattern',
      skipOffstage: skipOffstage,
    );
