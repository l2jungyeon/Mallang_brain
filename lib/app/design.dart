import 'dart:typed_data';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 말랑뇌 디자인 시스템.
///
/// 기준: 고령 사용자 모바일 UI 연구(큰 글씨·넓은 터치 영역·높은 대비·글자 있는 아이콘)와
/// 팀 UI 가이드(docs/08_UI_DESIGN_GUIDE.md: 보라 강조, 둥근 카드, 큰 글씨).
/// 글꼴은 Pretendard(SIL OFL 1.1, assets/fonts/pretendard/LICENSE.txt).
/// 상태는 색만으로 나타내지 않고 항상 아이콘과 문구를 함께 쓴다.
abstract final class AppColors {
  static const primary = Color(0xff6b4eff);
  static const primaryDeep = Color(0xff4b31d8);
  static const soft = Color(0xffefeaff);
  static const softer = Color(0xfff6f3ff);
  static const background = Color(0xfffbfaff);
  static const ink = Color(0xff1c1a36);
  static const muted = Color(0xff5c5a75);
  static const line = Color(0xffe6e1f5);

  // 상태 색: 글자색은 흰 배경 대비 4.5:1 이상.
  static const success = Color(0xff157a65);
  static const successSoft = Color(0xffe2f5ef);
  static const warning = Color(0xff9a5b00);
  static const warningSoft = Color(0xfffff1d9);
  static const alert = Color(0xffb83a30);
  static const alertSoft = Color(0xffffe8e4);

  // 캐릭터(말랑이)
  static const mascot = Color(0xffffb8cf);
  static const mascotShade = Color(0xfff48fb1);
  static const mascotLine = Color(0xffc2185b);
}

const appFontFamily = 'Pretendard';

/// 간격(4의 배수). 화면·카드·요소 사이 간격은 이 값만 쓴다(2026-11-30 UI 통일).
abstract final class AppGap {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 20.0;
}

/// 글자 체계(2026-11-30 UI 통일). 모든 화면이 배율 1.0(키우지 않음)에서 같은
/// 크기로 보이도록 크기·줄 간격을 여기서만 정한다. 화면 코드에서는 숫자 대신
/// Theme 의 textTheme 이나 아래 값을 쓴다.
///
/// | 이름 | 크기/줄 간격 | 쓰는 곳 |
/// |---|---|---|
/// | headline | 26 / 1.3 | 화면 큰 제목, 소개 카드 제목 |
/// | title | 22 / 1.35 | 앱바·카드·안내 상자 제목, 큰 숫자 |
/// | subtitle | 19 / 1.4 | 목록 항목 제목, 검사 중 지시 한 줄 |
/// | body | 18 / 1.5 | 본문(기본 글자) |
/// | small | 16 / 1.5 | 보조 설명·안내·배지·칩 |
/// | button | 19 (글자 버튼 17) | 버튼 |
/// | caption | 14 | 그림 출처 표시만 |
///
/// 검사·활동의 자극(외울 단어, 선 잇기 동그라미, 큰 숫자·기호)은 그림의 일부라
/// 따로 정한 크기를 쓴다.
abstract final class AppType {
  static const headline = 26.0;
  static const title = 22.0;
  static const subtitle = 19.0;
  static const body = 18.0;
  static const small = 16.0;
  static const button = 19.0;
  static const textButton = 17.0;

  /// 그림 아래 출처 표시(저작권 고지)에만 쓴다.
  static const caption = 14.0;

  static const headlineHeight = 1.3;
  static const titleHeight = 1.35;
  static const subtitleHeight = 1.4;
  static const bodyHeight = 1.5;
  static const labelHeight = 1.3;

  /// 칩·배지·한 줄 표시처럼 작은 굵은 글자.
  static TextStyle label(Color color) => TextStyle(
    fontFamily: appFontFamily,
    fontSize: small,
    height: labelHeight,
    fontWeight: FontWeight.w700,
    color: color,
  );
}

/// 상태 배지·안내의 성격. 색·아이콘을 함께 정한다.
enum Tone { info, success, warning, alert, neutral }

extension ToneColors on Tone {
  Color get foreground => switch (this) {
    Tone.info => AppColors.primaryDeep,
    Tone.success => AppColors.success,
    Tone.warning => AppColors.warning,
    Tone.alert => AppColors.alert,
    Tone.neutral => AppColors.muted,
  };
  Color get background => switch (this) {
    Tone.info => AppColors.soft,
    Tone.success => AppColors.successSoft,
    Tone.warning => AppColors.warningSoft,
    Tone.alert => AppColors.alertSoft,
    Tone.neutral => const Color(0xfff1f0f6),
  };
}

const _cardShadow = [
  BoxShadow(color: Color(0x146b4eff), blurRadius: 24, offset: Offset(0, 8)),
  BoxShadow(color: Color(0x0a1c1a36), blurRadius: 4, offset: Offset(0, 1)),
];

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.primary).copyWith(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    primaryContainer: AppColors.soft,
    onPrimaryContainer: AppColors.ink,
    secondary: AppColors.primaryDeep,
    surface: Colors.white,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    outline: AppColors.line,
    outlineVariant: AppColors.line,
    error: AppColors.alert,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: appFontFamily,
  );
  const tight = -0.3;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
  const buttonText = TextStyle(
    fontFamily: appFontFamily,
    fontSize: AppType.button,
    height: AppType.labelHeight,
    fontWeight: FontWeight.w700,
    letterSpacing: tight,
  );
  const body = TextStyle(
    fontSize: AppType.body,
    height: AppType.bodyHeight,
    color: AppColors.ink,
  );
  const title = TextStyle(
    fontSize: AppType.title,
    height: AppType.titleHeight,
    fontWeight: FontWeight.w700,
    letterSpacing: tight,
    color: AppColors.ink,
  );
  const headline = TextStyle(
    fontSize: AppType.headline,
    height: AppType.headlineHeight,
    fontWeight: FontWeight.w800,
    letterSpacing: tight,
    color: AppColors.ink,
  );
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    textTheme: base.textTheme
        .copyWith(
          // 큰 제목은 한 단계(headline)만 쓴다: display/headline 은 같은 크기.
          displaySmall: headline,
          headlineMedium: headline,
          headlineSmall: headline,
          titleLarge: title,
          titleMedium: const TextStyle(
            fontSize: AppType.subtitle,
            height: AppType.subtitleHeight,
            fontWeight: FontWeight.w700,
            letterSpacing: tight,
            color: AppColors.ink,
          ),
          // 본문: 그냥 Text(기본 bodyMedium)와 bodyLarge 가 같은 크기로 보이게.
          bodyLarge: body,
          bodyMedium: body,
          bodySmall: const TextStyle(
            fontSize: AppType.small,
            height: AppType.bodyHeight,
            color: AppColors.muted,
          ),
          // 작은 표시(칩·배지·입력 글자 수 등)도 보조 글자 크기 아래로 내려가지 않게.
          titleSmall: AppType.label(AppColors.ink),
          labelLarge: buttonText,
          labelMedium: AppType.label(AppColors.ink),
          labelSmall: AppType.label(AppColors.muted),
          // 위 스타일들은 새 TextStyle 이라 글꼴이 빠져 기기 기본 글꼴로 나왔다
          // (2026-11-25 실기기 확인) → 전부 Pretendard 로.
        )
        .apply(fontFamily: appFontFamily),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: appFontFamily,
        fontSize: AppType.title,
        height: AppType.titleHeight,
        fontWeight: FontWeight.w800,
        letterSpacing: tight,
        color: AppColors.ink,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 64),
        padding: const EdgeInsets.symmetric(
          horizontal: AppGap.xl,
          vertical: AppGap.l,
        ),
        shape: shape,
        textStyle: buttonText,
        backgroundColor: AppColors.primary,
        disabledBackgroundColor: const Color(0xffdcd7ee),
        disabledForegroundColor: AppColors.muted,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 58),
        padding: const EdgeInsets.symmetric(
          horizontal: AppGap.l,
          vertical: AppGap.m,
        ),
        shape: shape,
        textStyle: buttonText,
        foregroundColor: AppColors.primaryDeep,
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xffcfc6f7), width: 1.5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(
          horizontal: AppGap.m,
          vertical: AppGap.m,
        ),
        foregroundColor: AppColors.primaryDeep,
        textStyle: buttonText.copyWith(fontSize: AppType.textButton),
        shape: shape,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: AppColors.soft,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: const BorderSide(color: AppColors.muted, width: 2),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: const TextStyle(
        fontFamily: appFontFamily,
        fontSize: AppType.title,
        height: AppType.titleHeight,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: appFontFamily,
        fontSize: AppType.body,
        height: AppType.bodyHeight,
        color: AppColors.ink,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(
        fontFamily: appFontFamily,
        fontSize: AppType.small,
        height: AppType.bodyHeight,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.all(AppGap.l),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Color(0xffd4cdee), width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
    ),
  );
}

// Measure the title so large Korean text can wrap without clipping the toolbar.
AppBar appPageBar(BuildContext context, String title, {Widget? leading}) {
  final painter = TextPainter(
    text: TextSpan(
      text: title,
      style:
          Theme.of(context).appBarTheme.titleTextStyle ??
          const TextStyle(fontSize: AppType.title),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: math.max(80, MediaQuery.sizeOf(context).width - 112));
  final height = math.max(64.0, painter.height + 24);
  painter.dispose();
  return AppBar(
    title: Text(
      title,
      softWrap: true,
      overflow: TextOverflow.visible,
      textScaler: MediaQuery.textScalerOf(context),
    ),
    leading: leading,
    toolbarHeight: height,
  );
}

/// 아이콘을 둥근 연보라 타일에 올린다.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.size = 48, this.tone = Tone.info});
  final IconData icon;
  final double size;
  final Tone tone;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(size * 0.34),
    ),
    child: Icon(icon, size: size * 0.56, color: tone.foreground),
  );
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.icon,
    this.tinted = false,
    this.tone = Tone.info,
    this.contentAlignment = MainAxisAlignment.start,
    required this.children,
  });
  final String? title;
  final IconData? icon;
  final bool tinted;
  final Tone tone;

  /// 카드가 내용보다 높게 늘어났을 때([Grow]) 내용의 세로 위치.
  final MainAxisAlignment contentAlignment;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final heading = title == null
        ? null
        : Text(keepAll(title!), style: Theme.of(context).textTheme.titleLarge);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tinted ? null : Colors.white,
        gradient: tinted
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xfff1ecff), Color(0xfffaf7ff)],
              )
            : null,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: tinted ? const Color(0xffe3dbff) : AppColors.line,
        ),
        boxShadow: tinted ? null : _cardShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppGap.xl),
        child: Column(
          mainAxisAlignment: contentAlignment,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (icon != null && heading != null)
              Row(
                children: [
                  IconTile(icon!, tone: tone, size: 40),
                  const SizedBox(width: AppGap.m),
                  Expanded(child: heading),
                ],
              )
            else ...[
              if (icon != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconTile(icon!, tone: tone, size: 40),
                ),
              ?heading,
            ],
            if ((icon != null || heading != null) && children.isNotEmpty)
              const SizedBox(height: AppGap.m),
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: AppGap.m),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(
    this.text, {
    super.key,
    this.icon = Icons.info_outline,
    this.tone = Tone.info,
    this.detail,
  });
  final String text;
  final IconData icon;
  final Tone tone;

  /// 아래 굵은 한 줄(예: '2분 5초 · 순서 실수 2번').
  final String? detail;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      // 배지·값 타일은 안쪽 위아래 여백 8(카드 안에 여러 개가 쌓여도 한 화면에).
      padding: const EdgeInsets.symmetric(
        horizontal: AppGap.l,
        vertical: AppGap.s,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 20, color: tone.foreground),
          ),
          const SizedBox(width: AppGap.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  keepAll(text),
                  style: TextStyle(
                    fontSize: AppType.small,
                    height: AppType.bodyHeight,
                    fontWeight: FontWeight.w600,
                    color: tone == Tone.neutral
                        ? AppColors.ink
                        : tone.foreground,
                  ),
                ),
                if (detail != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppGap.xs),
                    child: Text(
                      keepAll(detail!),
                      style: const TextStyle(
                        fontSize: AppType.subtitle,
                        height: AppType.subtitleHeight,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// 작은 알약 모양 표시(예: '모델 분석', '건너뜀').
class ToneChip extends StatelessWidget {
  const ToneChip(this.text, {super.key, this.tone = Tone.info, this.icon});
  final String text;
  final Tone tone;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: tone.foreground),
          const SizedBox(width: AppGap.s),
        ],
        Flexible(child: Text(text, style: AppType.label(tone.foreground))),
      ],
    ),
  );
}

/// 작은 안내 문구(면책·저장 범위 등). 본문보다 덜 강조하되 대비는 유지한다.
class InfoNote extends StatelessWidget {
  const InfoNote(
    this.text, {
    super.key,
    this.icon = Icons.info_outline,
    this.large = false,
  });
  final String text;
  final IconData icon;

  /// 본문 크기(18)·진한 글씨. 쪽의 주 내용이 안내 목록일 때(결과 마지막 쪽).
  final bool large;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: EdgeInsets.only(top: large ? 4 : 2),
        child: Icon(
          icon,
          size: large ? 22 : 20,
          color: large ? AppColors.primary : AppColors.muted,
        ),
      ),
      const SizedBox(width: AppGap.s),
      Expanded(
        child: Text(
          keepAll(text),
          style: large
              ? Theme.of(context).textTheme.bodyLarge
              : Theme.of(context).textTheme.bodySmall,
        ),
      ),
    ],
  );
}

/// 검사 진행: '2 / 6 단계' 표시와 칸으로 나뉜 진행 막대.
class StepProgress extends StatelessWidget {
  const StepProgress({
    super.key,
    required this.position,
    required this.total,
    this.label = '단계',
    this.extra,
    this.compact = false,
  });
  final int position, total;
  final String label;

  /// 칩 없이 글 한 줄 + 얇은 막대(시계 그리기처럼 세로 자리가 귀한 화면, 2026-11-30).
  final bool compact;

  /// 아래 작은 한 줄(예: 데모·서버 분석 표시).
  final Widget? extra;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(
              flex: 3,
              child: compact
                  ? Text(
                      '$position / $total $label',
                      style: AppType.label(AppColors.primaryDeep),
                    )
                  : ToneChip(
                      '$position / $total $label',
                      icon: Icons.flag_outlined,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Row(
                children: [
                  for (var i = 0; i < math.max(total, 1); i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: Container(
                        height: compact ? 6 : 10,
                        decoration: BoxDecoration(
                          color: i < position
                              ? AppColors.primary
                              : AppColors.soft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (extra != null) ...[const SizedBox(height: AppGap.s), extra!],
      ],
    ),
  );
}

class PageLayout extends StatelessWidget {
  const PageLayout({
    super.key,
    required this.title,
    required this.children,
    this.leading,
  });
  final String title;
  final List<Widget> children;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: appPageBar(context, title, leading: leading),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final child in children)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: child,
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// 버튼 안의 아이콘+글자. FilledButton/OutlinedButton 타입을 그대로 두려고 child 로 쓴다.
class ButtonLabel extends StatelessWidget {
  const ButtonLabel(this.text, {super.key, this.icon, this.trailing = false});
  final String text;
  final IconData? icon;
  final bool trailing;
  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      textAlign: TextAlign.center,
      maxLines: 1,
      softWrap: false,
    );
    final content = icon == null
        ? label
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: trailing
                ? [label, const SizedBox(width: 8), Icon(icon, size: 24)]
                : [Icon(icon, size: 24), const SizedBox(width: 8), label],
          );
    return FittedBox(fit: BoxFit.scaleDown, child: content);
  }
}

/// 한국어를 단어(띄어쓰기) 단위로만 줄바꿈: 글자 사이에 줄바꿈 금지 문자(U+2060)를 넣는다.
/// 문구 안의 줄바꿈(문장마다 줄을 나눈 곳)은 그대로 둔다.
String keepAll(String text) => text
    .split('\n')
    .map(
      (line) => line
          .split(' ')
          .map((word) => word.characters.join('\u2060'))
          .join(' '),
    )
    .join('\n');

/// 상단 소개 카드: 캐릭터 + 제목 + 설명. 제목은 줄 단위로 고정하고 좁으면 글씨를 줄인다.
class HeroPanel extends StatelessWidget {
  const HeroPanel({
    super.key,
    required this.title,
    this.subtitle,
    this.mood = MascotMood.happy,
    this.trailing,
  });
  final String title;
  final String? subtitle;
  final MascotMood mood;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final mascot = (box.maxWidth * 0.24).clamp(64.0, 104.0);
      final titleStyle = Theme.of(context).textTheme.headlineMedium
          ?.copyWith(color: Colors.white);
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff7b5cff), Color(0xff9a7bff), Color(0xffc3a9ff)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x336b4eff),
              blurRadius: 28,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Stack(
          // [Grow] 로 카드가 내용보다 높아지면 글·캐릭터를 세로 가운데에 둔다.
          alignment: AlignmentDirectional.centerStart,
          children: [
            const Positioned(
              right: -30,
              top: -30,
              child: _Bubble(size: 140, opacity: 0.12),
            ),
            const Positioned(
              left: -20,
              bottom: -40,
              child: _Bubble(size: 110, opacity: 0.10),
            ),
            Padding(
              padding: const EdgeInsets.all(AppGap.xl),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final line in title.split('\n'))
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              line,
                              softWrap: false,
                              style: titleStyle,
                            ),
                          ),
                        if (subtitle != null) ...[
                          const SizedBox(height: AppGap.s),
                          Text(
                            keepAll(subtitle!),
                            style: const TextStyle(
                              fontSize: AppType.body,
                              height: AppType.bodyHeight,
                              color: Color(0xfff5f1ff),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        if (trailing != null) ...[
                          const SizedBox(height: AppGap.l),
                          trailing!,
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  MalangMascot(size: mascot, mood: mood),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size, required this.opacity});
  final double size, opacity;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: opacity),
    ),
  );
}

enum MascotMood { happy, cheer, think }

/// 말랑이: 직접 그린 말랑한 뇌 캐릭터(외부 이미지·라이선스 없음). 장식이라 읽지 않는다.
class MalangMascot extends StatelessWidget {
  const MalangMascot({super.key, this.size = 96, this.mood = MascotMood.happy});
  final double size;
  final MascotMood mood;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MascotPainter(mood)),
    ),
  );
}

class _MascotPainter extends CustomPainter {
  _MascotPainter(this.mood);
  final MascotMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.save();
    canvas.scale(s / 100);

    // 그림자
    canvas.drawOval(
      const Rect.fromLTWH(22, 86, 56, 9),
      Paint()..color = const Color(0x22000000),
    );

    // 몸(뇌): 둥근 덩어리 여러 개를 겹쳐 말랑한 윤곽을 만든다.
    final body = Path()
      ..addOval(const Rect.fromLTWH(14, 26, 40, 40))
      ..addOval(const Rect.fromLTWH(46, 26, 40, 40))
      ..addOval(const Rect.fromLTWH(26, 14, 30, 30))
      ..addOval(const Rect.fromLTWH(44, 14, 30, 30))
      ..addOval(const Rect.fromLTWH(18, 44, 64, 42));
    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xffffc9da), AppColors.mascot, AppColors.mascotShade],
      ).createShader(const Rect.fromLTWH(10, 10, 80, 80));
    canvas.drawPath(body, fill);

    // 주름(가운데 골 + 좌우 곡선)
    final fold = Paint()
      ..color = AppColors.mascotLine.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(50, 17)
        ..quadraticBezierTo(46, 26, 50, 34),
      fold,
    );
    canvas.drawPath(
      Path()
        ..moveTo(28, 32)
        ..quadraticBezierTo(34, 28, 38, 34),
      fold,
    );
    canvas.drawPath(
      Path()
        ..moveTo(62, 34)
        ..quadraticBezierTo(66, 28, 72, 32),
      fold,
    );
    canvas.drawPath(
      Path()
        ..moveTo(20, 50)
        ..quadraticBezierTo(24, 46, 28, 50),
      fold,
    );
    canvas.drawPath(
      Path()
        ..moveTo(72, 50)
        ..quadraticBezierTo(76, 46, 80, 50),
      fold,
    );

    // 하이라이트
    canvas.drawOval(
      const Rect.fromLTWH(30, 19, 12, 7),
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );

    // 볼
    final cheek = Paint()
      ..color = const Color(0xffff7fa8).withValues(alpha: 0.55);
    canvas.drawOval(const Rect.fromLTWH(27, 60, 11, 7), cheek);
    canvas.drawOval(const Rect.fromLTWH(62, 60, 11, 7), cheek);

    // 눈
    final eye = Paint()..color = AppColors.ink;
    if (mood == MascotMood.cheer) {
      final arc = Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        const Rect.fromLTWH(33, 50, 10, 9),
        math.pi,
        math.pi,
        false,
        arc,
      );
      canvas.drawArc(
        const Rect.fromLTWH(57, 50, 10, 9),
        math.pi,
        math.pi,
        false,
        arc,
      );
    } else {
      canvas.drawOval(const Rect.fromLTWH(35, 50, 7, 9), eye);
      canvas.drawOval(const Rect.fromLTWH(58, 50, 7, 9), eye);
      final glint = Paint()..color = Colors.white;
      canvas.drawCircle(const Offset(37.5, 52.5), 1.5, glint);
      canvas.drawCircle(const Offset(60.5, 52.5), 1.5, glint);
    }

    // 입
    final mouth = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    if (mood == MascotMood.think) {
      canvas.drawLine(const Offset(46, 67), const Offset(54, 66), mouth);
    } else {
      canvas.drawArc(
        const Rect.fromLTWH(44, 60, 12, 10),
        0.15 * math.pi,
        0.7 * math.pi,
        false,
        mouth,
      );
    }

    // 반짝임(응원)
    if (mood == MascotMood.cheer) {
      final star = Paint()..color = const Color(0xffffd54f);
      for (final c in const [Offset(12, 20), Offset(88, 16), Offset(90, 44)]) {
        final p = Path();
        for (var i = 0; i < 8; i++) {
          final r = i.isEven ? 6.0 : 2.2;
          final a = i * math.pi / 4 - math.pi / 2;
          final pt = c + Offset(math.cos(a) * r, math.sin(a) * r);
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        canvas.drawPath(p..close(), star);
      }
    }
    if (mood == MascotMood.think) {
      final dot = Paint()..color = Colors.white.withValues(alpha: 0.9);
      canvas.drawCircle(const Offset(84, 22), 3, dot);
      canvas.drawCircle(const Offset(90, 13), 4.5, dot);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MascotPainter old) => old.mood != mood;
}

/// 홈의 진행 흐름: 검사 → 결과 설명 → 두뇌 활동.
class JourneySteps extends StatelessWidget {
  const JourneySteps({super.key, required this.steps});
  final List<(IconData, String)> steps;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < steps.length; i++) ...[
        if (i > 0)
          const Padding(
            padding: EdgeInsets.only(top: 18),
            child: Icon(
              Icons.chevron_right_rounded,
              color: Color(0xffb7a9f2),
              size: 26,
            ),
          ),
        Expanded(
          child: Column(
            children: [
              IconTile(steps[i].$1, size: 56),
              const SizedBox(height: 8),
              Text(
                steps[i].$2,
                textAlign: TextAlign.center,
                style: AppType.label(AppColors.ink),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

/// 번호가 붙은 세로 단계 목록(검사 안내).
class NumberedStep extends StatelessWidget {
  const NumberedStep({
    super.key,
    required this.number,
    required this.title,
    this.detail,
    this.icon,
    this.last = false,
  });
  final int number;
  final String title;
  final String? detail;
  final IconData? icon;
  final bool last;
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$number',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: AppType.small,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (!last)
              Expanded(
                child: Container(
                  width: 3,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.soft,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: AppGap.m),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : AppGap.l, top: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 22, color: AppColors.primary),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        keepAll(title),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    keepAll(detail!),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// 스크롤 없는 화면 틀 (2026-11-23 사용자 요구: 노인 사용자, 휴대폰, 스크롤 금지).
// 한 화면 = 한 가지 일. 내용이 길면 스크롤 대신 '다음'으로 넘긴다.
// FitColumn 은 혹시 넘칠 때만 비율을 줄여 한 화면에 맞춘다(안전장치).
// ---------------------------------------------------------------------------

/// 시스템 글자 크기 확대를 이 배율까지만 받는다. 기본 글씨를 이미 크게 쓰므로
/// 그 이상은 한 화면에 들어가지 않는다.
const maxAppTextScale = 1.3;

Widget clampTextScale(BuildContext context, Widget child) {
  final media = MediaQuery.of(context);
  return MediaQuery(
    data: media.copyWith(
      textScaler: media.textScaler.clamp(
        minScaleFactor: 1,
        maxScaleFactor: maxAppTextScale,
      ),
    ),
    child: child,
  );
}

/// 모든 화면 본문의 바깥 여백(FitPage·활동 화면 공통).
const appPagePadding = EdgeInsets.fromLTRB(
  AppGap.xl,
  AppGap.xs,
  AppGap.xl,
  AppGap.m,
);

/// 스크롤 없는 페이지: 위(제목·진행) / 가운데(내용, 남는 공간 전부) / 아래(고정 버튼).
class FitPage extends StatelessWidget {
  const FitPage({
    super.key,
    required this.title,
    required this.body,
    this.leading,
    this.header,
    this.bottom,
    this.actions,
    this.bleed = 0,
  });
  final String title;
  final Widget body;
  final Widget? leading, header, bottom;
  final List<Widget>? actions;

  /// 본문만 좌우로 이만큼 더 넓게(위·아래 줄은 그대로). 시계 그림판처럼 화면 폭을
  /// 최대한 써야 하는 화면용(2026-11-30). 본문 안에서 글·버튼은 [bleed] 만큼 다시
  /// 들여 써서(TaskLayout.bleed) 다른 화면과 같은 줄에 맞춘다.
  final double bleed;
  @override
  Widget build(BuildContext context) => clampTextScale(context, _page(context));

  Widget _page(BuildContext context) {
    // 키보드가 떠 있으면 위(진행 표시)·아래(건너뛰기·중단)를 접어 입력칸과
    // 제출 버튼이 보이게 한다. Visibility 로 접어 위젯 구조는 그대로 둔다
    // (구조가 바뀌면 입력칸이 새로 만들어져 키보드가 닫힌다).
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: _fitBar(context, title, leading, actions),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: appPagePadding.copyWith(
                left: appPagePadding.left - bleed,
                right: appPagePadding.right - bleed,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 위·아래와 본문 사이 8(2026-11-30: 그림판·그림 칸을 넓히려고 12 → 8).
                  if (header != null) ...[
                    Visibility(
                      visible: !typing,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: bleed),
                        child: header!,
                      ),
                    ),
                    SizedBox(height: typing ? 0 : AppGap.s),
                  ],
                  Expanded(child: body),
                  if (bottom != null) ...[
                    SizedBox(height: typing ? 0 : AppGap.s),
                    Visibility(
                      visible: !typing,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: bleed),
                        child: bottom!,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

AppBar _fitBar(
  BuildContext context,
  String title,
  Widget? leading,
  List<Widget>? actions,
) => AppBar(
  title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
  leading: leading,
  actions: actions,
  toolbarHeight: 64,
);

/// 세로로 쌓되 넘치면 전체를 같은 비율로 줄여 한 화면에 맞춘다(스크롤 없음).
///
/// 자식 중 [Grow] 가 있으면, 배율을 정한 뒤에도 남는 아래 높이를 [Grow] 자식들이
/// 비율대로 나눠 가져 화면을 채운다(2026-11-30 사용자 요청: 홈 화면 아래 빈 공간).
class FitColumn extends StatelessWidget {
  const FitColumn({
    super.key,
    required this.children,
    this.spacing = 16,
    this.alignment = Alignment.topCenter,
  });
  final List<Widget> children;
  final double spacing;
  final Alignment alignment;
  @override
  Widget build(BuildContext context) {
    final spaced = [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) SizedBox(height: spacing),
        children[i],
      ],
    ];
    final fill = children.any((child) => child is Grow);
    return ScaleToFit(
      maxScale: fitColumnMaxScale,
      alignment: alignment,
      fill: fill,
      child: fill
          ? GrowColumn(children: spaced)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: spaced,
            ),
    );
  }
}

/// [FitColumn] 안에서 남는 세로 공간을 [flex] 비율만큼 받아 늘어나는 자식.
/// 늘어난 자식은 정해진 높이를 받으므로 내용을 가운데에 두게 만든다
/// ([HeroPanel] 은 자동, [SectionCard] 는 `contentAlignment`).
class Grow extends ParentDataWidget<GrowParentData> {
  const Grow({super.key, this.flex = 1, required super.child})
    : assert(flex > 0);
  final double flex;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as GrowParentData;
    if (data.flex == flex) return;
    data.flex = flex;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => GrowColumn;
}

class GrowParentData extends ContainerBoxParentData<RenderBox> {
  double flex = 0;
}

/// 자식을 화면 폭으로 세로로 쌓고, 받은 최소 높이보다 짧으면 [Grow] 자식을 늘린다.
/// 높이 제한이 없을 때(배율을 재는 동안)는 보통 Column 과 같다.
class GrowColumn extends MultiChildRenderObjectWidget {
  const GrowColumn({super.key, super.children});
  @override
  RenderGrowColumn createRenderObject(BuildContext context) =>
      RenderGrowColumn();
}

class RenderGrowColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, GrowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, GrowParentData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! GrowParentData) {
      child.parentData = GrowParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    var natural = 0.0, flexTotal = 0.0;
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as GrowParentData;
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      natural += child.size.height;
      flexTotal += data.flex;
      child = data.nextSibling;
    }
    final extra = flexTotal > 0 && constraints.minHeight > natural
        ? constraints.minHeight - natural
        : 0.0;
    var y = 0.0;
    child = firstChild;
    while (child != null) {
      final data = child.parentData! as GrowParentData;
      if (extra > 0 && data.flex > 0) {
        child.layout(
          BoxConstraints.tightFor(
            width: width,
            height: child.size.height + extra * data.flex / flexTotal,
          ),
          parentUsesSize: true,
        );
      }
      data.offset = Offset(0, y);
      y += child.size.height;
      child = data.nextSibling;
    }
    size = constraints.constrain(Size(width, y));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// 몇 번째 페이지인지 점으로 보여 준다.
class PageDots extends StatelessWidget {
  const PageDots({super.key, required this.index, required this.count});
  final int index, count;
  @override
  Widget build(BuildContext context) => Semantics(
    label: '${index + 1} / $count 쪽',
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == index ? 22 : 10,
            height: 10,
            decoration: BoxDecoration(
              color: i == index ? AppColors.primary : const Color(0xffd9d1fb),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
      ],
    ),
  );
}

/// 아래 고정 '이전 / 다음' 버튼. 마지막 쪽에서는 [last] 를 대신 보여 준다.
class PagerBar extends StatelessWidget {
  const PagerBar({
    super.key,
    required this.index,
    required this.count,
    required this.onChanged,
    this.last,
    this.lastNote,
    this.nextLabel = '다음',
    this.previousOnLast = true,
  });
  final int index, count;
  final ValueChanged<int> onChanged;

  /// 마지막 쪽 아래의 '이전'. false 면 화면 위 뒤로 가기만(결과 마지막 쪽).
  final bool previousOnLast;

  /// 마지막 쪽의 주요 버튼. 버튼 하나면 다른 쪽의 '이전 | 다음'과 같은 자리에
  /// 놓고, 여러 줄 묶음이면 위에 쌓고 '이전'을 아래에 둔다.
  final Widget? last;

  /// 마지막 쪽에서만 버튼 위에 보이는 짧은 안내(예: 동의 안내).
  final Widget? lastNote;
  final String nextLabel;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (count > 1) ...[
        // 쪽이 많으면 점만으로는 남은 양을 알기 어려워 숫자를 함께 쓴다.
        if (count > 4)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: PageDots(index: index, count: count),
                ),
              ),
              const SizedBox(width: AppGap.s),
              Text(
                '${index + 1} / $count쪽',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          )
        else
          PageDots(index: index, count: count),
        const SizedBox(height: AppGap.m),
      ],
      if (index == count - 1 && last != null) ...[
        if (lastNote != null) ...[lastNote!, const SizedBox(height: AppGap.s)],
        if (index > 0 && last is ButtonStyleButton)
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onChanged(index - 1),
                  child: const ButtonLabel(
                    '이전',
                    icon: Icons.arrow_back_rounded,
                  ),
                ),
              ),
              const SizedBox(width: AppGap.m),
              Expanded(flex: 2, child: last!),
            ],
          )
        else ...[
          last!,
          if (index > 0 && previousOnLast) ...[
            const SizedBox(height: AppGap.s),
            OutlinedButton(
              onPressed: () => onChanged(index - 1),
              child: const ButtonLabel('이전', icon: Icons.arrow_back_rounded),
            ),
          ],
        ],
      ] else
        Row(
          children: [
            if (index > 0) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onChanged(index - 1),
                  child: const ButtonLabel(
                    '이전',
                    icon: Icons.arrow_back_rounded,
                  ),
                ),
              ),
              const SizedBox(width: AppGap.m),
            ],
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: index < count - 1
                    ? () => onChanged(index + 1)
                    : null,
                child: ButtonLabel(
                  nextLabel,
                  icon: Icons.arrow_forward_rounded,
                  trailing: true,
                ),
              ),
            ),
          ],
        ),
    ],
  );
}

/// 쪽 넘김 화면: [pages] 중 하나만 보여 주고 아래에 이전/다음.
class PagedBody extends StatefulWidget {
  const PagedBody({
    super.key,
    required this.pages,
    this.last,
    this.lastNote,
    this.footer,
    this.previousOnLast = true,
    this.page,
  });
  final List<Widget> pages;

  /// 밖에서 쪽 번호를 보고 바꾸려면(예: 화면 위 화살표를 '이전'으로). 없으면 안에서.
  final ValueNotifier<int>? page;

  /// [PagerBar.previousOnLast].
  final bool previousOnLast;

  /// 마지막 쪽의 아래 버튼(예: '검사 시작하기'). 없으면 다음 버튼이 비활성.
  final Widget? last;

  /// 마지막 쪽 버튼 위 짧은 안내([PagerBar.lastNote]).
  final Widget? lastNote;

  /// 버튼 아래 작은 보조 동작(예: 건너뛰기).
  final Widget? footer;
  @override
  State<PagedBody> createState() => _PagedBodyState();
}

class _PagedBodyState extends State<PagedBody> {
  int _index = 0;

  /// 쪽 목록이 바뀌어 옮긴 쪽 번호(밖의 [PagedBody.page] 에는 그 프레임이 끝난 뒤에
  /// 알린다: 빌드 도중에 알리면 같은 값을 보는 다른 위젯이 빌드 중에 바뀐다).
  int? _moved;
  int get index => _moved ?? widget.page?.value ?? _index;
  set index(int value) {
    final page = widget.page;
    if (page == null) {
      _index = value;
    } else if (page.value != value) {
      page.value = value;
    }
  }

  @override
  void initState() {
    super.initState();
    widget.page?.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.page?.removeListener(_changed);
    super.dispose();
  }

  /// 쪽 목록이 바뀌면(예: 결과 설명이 늦게 도착해 쪽이 끼어듦) key 가 같은
  /// 쪽을 찾아 그 쪽에 머문다. key 가 없는 쪽은 번호를 그대로 쓴다.
  @override
  void didUpdateWidget(PagedBody old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page) {
      old.page?.removeListener(_changed);
      widget.page?.addListener(_changed);
    }
    if (old.pages.isEmpty) return;
    final current = old.pages[index.clamp(0, old.pages.length - 1)].key;
    if (current == null) return;
    final moved = widget.pages.indexWhere((p) => p.key == current);
    if (moved < 0) return;
    final page = widget.page;
    if (page == null) {
      _index = moved;
    } else if (page.value != moved) {
      _moved = moved;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _moved = null;
        if (mounted) page.value = moved;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = index.clamp(0, widget.pages.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: KeyedSubtree(
            key: widget.pages[i].key ?? ValueKey(i),
            child: widget.pages[i],
          ),
        ),
        const SizedBox(height: AppGap.m),
        PagerBar(
          index: i,
          count: widget.pages.length,
          onChanged: (v) => setState(() => index = v),
          last: widget.last,
          lastNote: widget.lastNote,
          previousOnLast: widget.previousOnLast,
        ),
        ?widget.footer,
      ],
    );
  }
}

/// 큰 아이콘 + 한두 줄 안내(검사 전 주의 등).
class TipRow extends StatelessWidget {
  const TipRow(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconTile(icon, size: 52),
      const SizedBox(width: AppGap.m),
      Expanded(
        child: Text(
          keepAll(text),
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    ],
  );
}

/// 검사 화면 맨 위의 짧은 안내(제목 한 줄 + 설명 한두 줄). 카드보다 낮게.
class PromptBox extends StatelessWidget {
  const PromptBox({
    super.key,
    required this.title,
    this.text,
    this.icon,
    this.trailing,
    this.dense = false,
  });
  final String title;
  final String? text;
  final IconData? icon;
  final Widget? trailing;

  /// 좁은 자리용(시계 그리기 지시문: 그림판이 화면 폭을 다 써서 안내 칸이 두 줄
  /// 높이뿐). 제목을 작은 굵은 글자(16)로, 위아래 여백을 8로 줄여 배율 1.0 으로
  /// 들어가게 한다(2026-11-30 UI 통일: 예전에는 0.7배로 줄어 15px 로 보였다).
  final bool dense;

  /// 아이콘은 제목 줄 앞에 작게, 설명은 상자 폭 전체를 쓴다(2026-11-25:
  /// 왼쪽 아이콘 칸 때문에 줄 수가 늘어 그림판·그림이 작아졌다).
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: AppGap.l,
        vertical: dense ? 6 : AppGap.m,
      ),
      decoration: BoxDecoration(
        color: AppColors.softer,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xffe3dbff)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Icon(icon, size: 26, color: AppColors.primary),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  keepAll(title),
                  style: dense
                      ? AppType.label(AppColors.ink)
                      : theme.titleLarge,
                ),
              ),
            ],
          ),
          if (text != null) ...[
            SizedBox(height: dense ? 2 : AppGap.xs),
            Text(
              keepAll(text!),
              style: dense
                  ? theme.bodySmall?.copyWith(color: AppColors.ink)
                  : theme.bodyLarge,
            ),
          ],
          if (trailing != null) ...[const SizedBox(height: 8), trailing!],
        ],
      ),
    );
  }
}

/// 두 버튼을 나란히(왼쪽 보조, 오른쪽 주요).
class ActionPair extends StatelessWidget {
  const ActionPair({super.key, required this.secondary, required this.primary});
  final Widget secondary, primary;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: secondary),
      const SizedBox(width: 12),
      Expanded(child: primary),
    ],
  );
}

/// 기존 세로 내용을 스크롤 없이 한 화면에: 넘칠 때만 같은 비율로 줄인다.
class FitBox extends StatelessWidget {
  const FitBox({
    super.key,
    required this.child,
    this.alignment = Alignment.topCenter,
  });
  final Widget child;
  final Alignment alignment;
  @override
  Widget build(BuildContext context) =>
      ScaleToFit(alignment: alignment, child: child);
}

/// [FitColumn] 이 내용이 적을 때 키우는 최대 배율.
///
/// 1.0 = 키우지 않는다(2026-11-30 UI 통일). 예전 1.25 는 내용이 적은 화면만
/// 글씨가 최대 25% 커져 화면마다 글자 크기·간격이 달랐고, 내용이 한 줄만 늘어도
/// (동의 체크, 안내 문구) 화면 전체 배율이 바뀌었다. 남는 높이는 [Grow] 로 채운다.
const fitColumnMaxScale = 1.0;

/// 내용을 화면 폭에 맞게 배치한 뒤 높이에 맞도록 통째로 키우거나 줄인다.
///
/// FittedBox 는 폭을 정해 둔 채 줄여 양옆이 비고(실기기에서 안내 상자가 좁아
/// 보임), 내용이 적으면 키우지 않아 아래가 비었다(2026-11-25 사용자 요청: 가운데
/// 블록을 화면에 꽉 차게). 여기서는 배율 s 를 고르고 폭 W/s 로 다시 배치해,
/// 줄이든 키우든 화면 폭을 다 쓰고 높이(최대 [maxScale]배)도 채운다.
class ScaleToFit extends SingleChildRenderObjectWidget {
  const ScaleToFit({
    super.key,
    this.maxScale = 1,
    this.alignment = Alignment.topCenter,
    this.fill = false,
    super.child,
  });
  final double maxScale;
  final Alignment alignment;

  /// 배율을 정한 뒤 마지막 배치에서 남는 높이를 최소 높이로 넘겨 자식이 채우게 한다
  /// ([GrowColumn]). 배율은 그대로라 글씨 크기는 바뀌지 않는다.
  final bool fill;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderScaleToFit(maxScale, alignment, fill);
  @override
  void updateRenderObject(
    BuildContext context,
    RenderScaleToFit renderObject,
  ) => renderObject
    ..maxScale = maxScale
    ..alignment = alignment
    ..fill = fill;
}

class RenderScaleToFit extends RenderProxyBox {
  RenderScaleToFit(this._maxScale, this._alignment, [this._fill = false]);
  static const _minScale = 0.3;
  double _maxScale;
  Alignment _alignment;
  bool _fill;
  double _scale = 1;
  Offset _shift = Offset.zero;

  /// 마지막 배치에서 고른 배율(테스트·화면 점검 도구용).
  double get scale => _scale;

  set maxScale(double value) {
    if (value == _maxScale) return;
    _maxScale = value;
    markNeedsLayout();
  }

  set fill(bool value) {
    if (value == _fill) return;
    _fill = value;
    markNeedsLayout();
  }

  set alignment(Alignment value) {
    if (value == _alignment) return;
    _alignment = value;
    markNeedsLayout();
  }

  Matrix4 get _transform =>
      Matrix4.translationValues(_shift.dx, _shift.dy, 0)
        ..scaleByDouble(_scale, _scale, 1, 1);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.hasBoundedWidth && constraints.hasBoundedHeight
      ? constraints.biggest
      : constraints.smallest;

  @override
  void performLayout() {
    final box = child;
    final width = constraints.maxWidth, height = constraints.maxHeight;
    if (box == null) {
      size = constraints.smallest;
      return;
    }
    if (!width.isFinite || !height.isFinite) {
      box.layout(constraints, parentUsesSize: true);
      _scale = 1;
      _shift = Offset.zero;
      size = constraints.constrain(box.size);
      return;
    }
    // 폭 width/s 로 배치했을 때의 (배율 적용 전) 높이. 폭이 좁을수록 줄이
    // 늘어 높아지므로 s 에 대해 단조 증가한다.
    double laidOut(double s) {
      box.layout(
        BoxConstraints.tightFor(width: width / s),
        parentUsesSize: true,
      );
      return box.size.height;
    }

    // 조건이 [lo] 에서 참, [hi] 에서 거짓일 때 참인 가장 큰 배율.
    double largest(double lo, double hi, bool Function(double) ok) {
      if (ok(hi)) return hi;
      for (var i = 0; i < 12; i++) {
        final mid = (lo + hi) / 2;
        if (ok(mid)) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      return lo;
    }

    final natural = laidOut(1);
    final double scale;
    if (natural > height) {
      // 넘치면 더 넓게 배치한 뒤 줄여 화면 폭을 다 쓴다(줄 수는 줄어든다).
      scale = largest(_minScale, 1, (s) => laidOut(s) * s <= height);
    } else if (_maxScale > 1) {
      // 키울 때는 줄바꿈·타일 줄 수가 바뀌지 않는 데까지만(2026-11-25 실기기:
      // 선 잇기 예시 4개가 3+1 로 깨짐, '결과예/요' 처럼 어색한 줄바꿈).
      scale = largest(1, _maxScale, (s) {
        final h = laidOut(s);
        return h * s <= height && h <= natural + 0.5;
      });
    } else {
      scale = 1;
    }
    if (_fill) {
      box.layout(
        BoxConstraints(
          minWidth: width / scale,
          maxWidth: width / scale,
          minHeight: height / scale,
        ),
        parentUsesSize: true,
      );
    } else {
      laidOut(scale);
    }
    _scale = scale;
    final drawn = box.size * scale;
    size = constraints.constrain(Size(width, drawn.height));
    _shift = _alignment.alongOffset(
      Offset(size.width - drawn.width, size.height - drawn.height),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      (context, offset) => context.paintChild(child!, offset),
      oldLayer: layer is TransformLayer ? layer as TransformLayer : null,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final box = child;
    if (box == null) return false;
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (result, position) => box.hitTest(result, position: position),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);
}

/// 오늘 활동이 어디까지 왔는지: 깃발에서 트로피까지 점이 선으로 이어진 길 지도
/// (2026-11-30 사용자 요청: '활동 2 / 8' 글 대신 흐름이 보이게). 지난 활동은 ✓,
/// 지금 활동은 큰 보라 점에 번호, 남은 활동은 빈 점.
class RoadmapLine extends StatelessWidget {
  const RoadmapLine({
    super.key,
    required this.index,
    required this.total,
    this.note,
  });

  /// 지금 활동(0부터).
  final int index;
  final int total;

  /// 오른쪽 끝 작은 표시(예: '데모').
  final String? note;

  @override
  Widget build(BuildContext context) {
    Widget line(bool done) => Expanded(
      child: Container(
        height: 3,
        decoration: BoxDecoration(
          color: done ? AppColors.primary : AppColors.soft,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
    Widget node(int i) {
      if (i < index) {
        return Container(
          width: 16,
          height: 16,
          decoration: const BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_rounded, size: 12, color: Colors.white),
        );
      }
      if (i == index) {
        return Container(
          key: const ValueKey('roadmap_current'),
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.soft, width: 3),
          ),
          child: Text(
            '${i + 1}',
            style: AppType.label(Colors.white).copyWith(fontSize: 14),
          ),
        );
      }
      return Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xffcfc6f7), width: 2),
        ),
      );
    }

    final finished = index >= total - 1;
    return Semantics(
      label: '오늘 활동 $total개 중 ${index + 1}번째',
      excludeSemantics: true,
      child: SizedBox(
        height: 32,
        child: Row(
          children: [
            const Icon(Icons.flag_rounded, size: 20, color: AppColors.primary),
            line(index > 0 || total > 0),
            for (var i = 0; i < total; i++) ...[node(i), line(i < index)],
            Icon(
              Icons.emoji_events_rounded,
              size: 22,
              color: finished ? AppColors.primary : const Color(0xffcfc6f7),
            ),
            if (note != null) ...[
              const SizedBox(width: AppGap.s),
              ToneChip(note!, tone: Tone.warning),
            ],
          ],
        ),
      ),
    );
  }
}

/// 상태에 따라 바뀌거나 나타나는 짧은 글(잘못 눌렀을 때 안내, 동의 안내 등)의
/// 자리를 미리 잡아 두는 칸(2026-11-30 UI 통일).
///
/// [candidates] 중 가장 높은 글의 높이를 항상 차지하므로, 글이 바뀌거나 사라져도
/// 주변 배치(판 크기·버튼 위치·한 화면 맞춤 배율)가 움직이지 않는다. [text] 가
/// null 이면 빈 자리만 남는다. [maxLines] 를 주면 그 줄 수만큼 자리를 잡는다.
class StableText extends StatelessWidget {
  const StableText(
    this.text, {
    super.key,
    this.candidates = const [],
    this.style,
    this.textAlign = TextAlign.start,
    this.maxLines,
  });
  final String? text;
  final List<String> candidates;
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final resolved = DefaultTextStyle.of(context).style.merge(style);
      final scaler = MediaQuery.textScalerOf(context);
      final direction = Directionality.of(context);
      double measure(String value) {
        final painter = TextPainter(
          text: TextSpan(text: value, style: resolved),
          textDirection: direction,
          textAlign: textAlign,
          textScaler: scaler,
          maxLines: maxLines,
        )..layout(maxWidth: box.maxWidth);
        final height = painter.height;
        painter.dispose();
        return height;
      }

      var height = 0.0;
      for (final value in [
        ...candidates,
        ?text,
        if (maxLines != null) List.filled(maxLines!, '가').join('\n'),
      ]) {
        height = math.max(height, measure(value));
      }
      return SizedBox(
        width: double.infinity,
        height: height,
        child: text == null
            ? null
            : Text(
                text!,
                style: resolved,
                textAlign: textAlign,
                maxLines: maxLines,
                overflow: maxLines == null ? null : TextOverflow.ellipsis,
              ),
      );
    },
  );
}

/// 한 줄짜리 작은 표시(검사 중 데모·서버 출처 등). 길면 말줄임.
class BannerLine extends StatelessWidget {
  const BannerLine(this.text, {super.key, this.icon, this.tone = Tone.info});
  final String text;
  final IconData? icon;
  final Tone tone;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (icon != null) ...[
        Icon(icon, size: 18, color: tone.foreground),
        const SizedBox(width: AppGap.s),
      ],
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.label(tone.foreground),
        ),
      ),
    ],
  );
}

/// 검사 화면 공통 배치: 위 안내(화면 높이의 [promptShare]까지, 넘치면 줄임) /
/// 가운데 본문(남는 공간 전부) / 아래 버튼. 스크롤 없음.
/// 화면이 아주 낮으면(작은 폰·큰 글씨) 본문 높이를 정해 두고 전체를 같은 비율로 줄인다.
/// 화면 키보드 높이(dp). Scaffold 안쪽 MediaQuery 에서는 키보드 높이가 지워져
/// 0으로 보이므로 화면(View)에서 직접 읽는다.
double keyboardInset(BuildContext context) {
  final view = View.of(context);
  return view.viewInsets.bottom / view.devicePixelRatio;
}

class TaskLayout extends StatefulWidget {
  const TaskLayout({
    super.key,
    this.prompt,
    this.compactPrompt,
    required this.body,
    this.actions = const [],
    this.promptShare = 0.3,
    this.fillWidthAspect,
    this.bleed = 0,
  });
  final Widget? prompt;

  /// 안내·버튼을 좌우로 이만큼 들여 쓴다. 본문(그림판)은 받은 폭을 다 쓴다
  /// ([FitPage.bleed] 와 같이 쓴다).
  final double bleed;

  /// 키보드가 떠 있을 때 [prompt] 대신 보일 짧은 안내(예: 제목만).
  final Widget? compactPrompt;
  final Widget body;
  final List<Widget> actions;
  final double promptShare;

  /// 주면 본문을 화면 폭에 꽉 차는 이 비율(가로/세로)로 먼저 잡고, 안내는 남는
  /// 높이에 맞춰 줄인다([promptShare] 대신). 안내가 [_minPromptHeight]보다
  /// 작아져야 하면 그만큼 본문을 줄인다(2026-11-25 사용자 요청: 시계 그림판을
  /// 화면 폭까지 넓은 정사각형으로).
  final double? fillWidthAspect;
  @override
  State<TaskLayout> createState() => _TaskLayoutState();
}

class _TaskLayoutState extends State<TaskLayout> {
  static const _lowHeight = 440.0;

  /// [TaskLayout.fillWidthAspect] 일 때 안내에 남기는 최소 높이(글자 배율 1 기준).
  /// 360×780dp 폰(실기기)에서 시계 그림판이 폭을 다 쓰고 지시문은 두 줄로
  /// 줄어 보이는 높이.
  static const _minPromptHeight = 60.0;

  /// 낮은 화면 모드로 바뀌어 [body] 의 부모가 달라져도 입력칸 등의 상태·포커스를
  /// 그대로 옮긴다(2026-11-25 실기기: 키보드가 뜨자마자 닫혀 회상 입력 불가).
  final _bodyKey = GlobalKey(debugLabel: 'TaskLayout.body');

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // 키보드 때문에 줄어든 높이로 모드를 바꾸지 않도록 키보드 높이를 더해 판단한다.
      final keyboard = keyboardInset(context);
      final low = box.hasBoundedHeight && box.maxHeight + keyboard < _lowHeight;
      final prompt = keyboard > 0 && widget.compactPrompt != null
          ? widget.compactPrompt
          : widget.prompt;
      final body = KeyedSubtree(key: _bodyKey, child: widget.body);
      final aspect = widget.fillWidthAspect;
      Widget inset(Widget child) => widget.bleed == 0
          ? child
          : Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.bleed),
              child: child,
            );
      if (!low && aspect != null && box.hasBoundedHeight) {
        return CustomMultiChildLayout(
          delegate: _FillWidthLayout(
            aspect: aspect,
            // 안내 글자가 너무 작아지지 않게: 큰 글씨 설정이면 그만큼 더 남긴다.
            minPrompt: MediaQuery.textScalerOf(context)
                .scale(_TaskLayoutState._minPromptHeight),
          ),
          children: [
            if (prompt != null)
              LayoutId(
                id: _Slot.prompt,
                child: inset(FitBox(child: prompt)),
              ),
            LayoutId(id: _Slot.body, child: body),
            LayoutId(
              id: _Slot.actions,
              child: inset(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final action in widget.actions) ...[
                      const SizedBox(height: 8),
                      action,
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      }
      final column = Column(
        mainAxisSize: low ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (prompt != null) ...[
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: low
                    ? 150
                    : box.hasBoundedHeight
                    ? box.maxHeight * widget.promptShare
                    : double.infinity,
              ),
              child: inset(FitBox(child: prompt)),
            ),
            const SizedBox(height: AppGap.m),
          ],
          if (low)
            SizedBox(height: 220, child: body)
          else
            Expanded(child: body),
          for (final action in widget.actions) ...[
            const SizedBox(height: 8),
            inset(action),
          ],
        ],
      );
      return low ? FitBox(child: column) : column;
    },
  );
}

enum _Slot { prompt, body, actions }

/// [TaskLayout.fillWidthAspect] 배치: 아래 버튼 → 본문(폭에 꽉 찬 비율, 안내 최소
/// 높이는 남김) → 안내(남는 높이에 맞춰 줄임) 순으로 크기를 정한다. 안내가 덜
/// 줄어도 되면 남는 높이는 본문 칸이 받는다(본문은 그 안에서 가운데).
class _FillWidthLayout extends MultiChildLayoutDelegate {
  _FillWidthLayout({required this.aspect, required this.minPrompt});
  final double aspect, minPrompt;

  /// 안내와 그림판 사이(그림판을 넓히려고 8).
  static const _gap = AppGap.s;

  @override
  void performLayout(Size size) {
    final width = size.width;
    final actions = layoutChild(
      _Slot.actions,
      BoxConstraints.tightFor(width: width),
    ).height;
    final hasPrompt = hasChild(_Slot.prompt);
    final free = math.max(0.0, size.height - actions - (hasPrompt ? _gap : 0));
    var top = 0.0;
    if (hasPrompt) {
      // 안내는 제 크기(배율 1.0)를 먼저 받고, 그림판은 남는 높이를 다 쓴다. 그림판이
      // 가장 큰 크기의 80% 아래로 내려가야 할 때만 안내를 줄인다(2026-11-30: 그림판을
      // 넓히자 연습 안내가 0.9배로 눌렸다).
      final full = math.min(width / aspect, free);
      final prompt = layoutChild(
        _Slot.prompt,
        BoxConstraints(
          minWidth: width,
          maxWidth: width,
          maxHeight: math.max(minPrompt, free - full * 0.8),
        ),
      );
      positionChild(_Slot.prompt, Offset.zero);
      top = prompt.height + _gap;
    }
    layoutChild(
      _Slot.body,
      BoxConstraints.tight(
        Size(width, math.max(0.0, size.height - actions - top)),
      ),
    );
    positionChild(_Slot.body, Offset(0, top));
    positionChild(_Slot.actions, Offset(0, size.height - actions));
  }

  @override
  bool shouldRelayout(_FillWidthLayout oldDelegate) =>
      oldDelegate.aspect != aspect || oldDelegate.minPrompt != minPrompt;
}

/// 큰 숫자 하나와 이름(예: '2분 5초' / '걸린 시간').
class ValueTile extends StatelessWidget {
  const ValueTile({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.tone = Tone.info,
  });
  final String value, label;
  final IconData? icon;
  final Tone tone;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppGap.l,
      vertical: AppGap.s,
    ),
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: tone.foreground),
              const SizedBox(width: AppGap.s),
            ],
            Flexible(
              child: Text(
                keepAll(label),
                style: AppType.label(tone.foreground),
              ),
            ),
          ],
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: AppType.title,
            height: AppType.titleHeight,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
      ],
    ),
  );
}

/// 값 타일을 두 칸씩 나란히.
class ValueGrid extends StatelessWidget {
  const ValueGrid({super.key, required this.tiles});
  final List<Widget> tiles;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < tiles.length; i += 2) ...[
        if (i > 0) const SizedBox(height: AppGap.m),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tiles[i]),
              const SizedBox(width: AppGap.m),
              Expanded(
                child: i + 1 < tiles.length
                    ? tiles[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

/// 안내 카드: 위에 아이콘 + 굵은 이름, 아래에 설명을 넓게.
class GuideCard extends StatelessWidget {
  const GuideCard({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.tone = Tone.info,
  });
  final IconData icon;
  final String title, text;
  final Tone tone;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppGap.l),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconTile(icon, size: 40, tone: tone),
            const SizedBox(width: AppGap.m),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(keepAll(text), style: Theme.of(context).textTheme.bodyLarge),
      ],
    ),
  );
}

/// 번호가 큰 한 단계 안내.
class StepCard extends StatelessWidget {
  const StepCard({
    super.key,
    required this.number,
    required this.text,
    this.label,
  });
  final int number;
  final String text;

  /// 글 위 작은 이름(예: '뇌 건강 꿀팁'). 번호 목록의 항목 종류를 나눈다.
  final String? label;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
        ),
        child: Text(
          '$number',
          style: const TextStyle(
            color: Colors.white,
            fontSize: AppType.subtitle,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      const SizedBox(width: AppGap.m),
      Expanded(
        child: Padding(
          padding: EdgeInsets.only(top: label == null ? 6 : 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label != null)
                Text(label!, style: AppType.label(AppColors.primaryDeep)),
              Text(keepAll(text), style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
      ),
    ],
  );
}

/// 사용자가 그린 시계 그림(앱 안 PNG)을 둥근 흰 판에 보여 준다.
/// 결과 화면의 시계 그림. 누르면 전체 화면으로 크게 보고, 아무 곳이나 다시 누르면
/// 닫힌다(2026-11-30 사용자 요청). 오른쪽 아래 돋보기가 누를 수 있다는 표시.
class DrawingThumb extends StatelessWidget {
  const DrawingThumb({
    super.key,
    required this.png,
    this.size = 200,
    this.zoomable = true,
  });
  final List<int> png;
  final double size;
  final bool zoomable;
  @override
  Widget build(BuildContext context) {
    final thumb = Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xffcfc6f7), width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.memory(
          Uint8List.fromList(png),
          fit: BoxFit.contain,
          semanticLabel: '직접 그린 시계 그림',
          gaplessPlayback: true,
        ),
      ),
    );
    if (!zoomable) return Center(child: thumb);
    return Center(
      child: Semantics(
        button: true,
        label: '그림 크게 보기',
        child: GestureDetector(
          key: const ValueKey('drawing_thumb'),
          behavior: HitTestBehavior.opaque,
          onTap: () => showDrawingFullScreen(context, png),
          child: Stack(
            children: [
              thumb,
              Positioned(
                right: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.zoom_in_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 그림을 화면 가득(폭 또는 높이에 맞춰) 보여 준다. 어디를 눌러도 닫힌다.
Future<void> showDrawingFullScreen(BuildContext context, List<int> png) =>
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black54,
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (context, _, _) => DrawingFullScreen(png: png),
        transitionsBuilder: (context, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween(begin: 0.6, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );

class DrawingFullScreen extends StatelessWidget {
  const DrawingFullScreen({super.key, required this.png});
  final List<int> png;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '눌러서 그림 닫기',
    child: GestureDetector(
      key: const ValueKey('drawing_full_screen'),
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).maybePop(),
      child: Material(
        color: Colors.white,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppGap.s),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Image.memory(
                        Uint8List.fromList(png),
                        fit: BoxFit.contain,
                        semanticLabel: '직접 그린 시계 그림',
                        gaplessPlayback: true,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppGap.s),
                  child: Text(
                    '아무 곳이나 누르면 작아져요',
                    style: const TextStyle(
                      fontSize: AppType.small,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
