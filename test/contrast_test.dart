import 'dart:io';
import 'dart:math';

import 'package:diary_app/utils/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _ratio(Color a, Color b) {
  final l = [a.computeLuminance(), b.computeLuminance()];
  return (l.reduce(max) + 0.05) / (l.reduce(min) + 0.05);
}

/// ボタンとお知らせの字が読めること（濃淡の比 4.5 以上）。
void main() {
  for (final (name, theme) in [
    ('明るい', AppTheme.lightTheme),
    ('ダーク', AppTheme.darkTheme),
  ]) {
    for (final (label, fill) in [
      ('赤', AppTheme.dangerFill),
      ('緑', AppTheme.successFill),
      ('オレンジ', AppTheme.warningFill),
      ('色の指定なし', null),
    ]) {
      testWidgets('お知らせ（$label・$name）', (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: const Text('notice'), backgroundColor: fill)),
                child: const Text('show'),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('show'));
        await tester.pumpAndSettle();
        final text = tester.widget<RichText>(find.descendant(
            of: find.text('notice'), matching: find.byType(RichText)));
        final box = tester.widget<Material>(find
            .ancestor(of: find.text('notice'), matching: find.byType(Material))
            .first);
        expect(_ratio(text.text.style!.color!, box.color!),
            greaterThanOrEqualTo(4.5));
      });
    }

    testWidgets('消すボタン（$name）', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: FilledButton(
            onPressed: () {},
            style: AppTheme.dangerButton,
            child: const Text('delete'),
          ),
        ),
      ));
      final text = tester.widget<RichText>(find.descendant(
            of: find.text('delete'), matching: find.byType(RichText)));
      final box = tester.widget<Material>(find
          .ancestor(of: find.text('delete'), matching: find.byType(Material))
          .first);
      expect(_ratio(text.text.style!.color!, box.color!),
          greaterThanOrEqualTo(4.5));
    });
  }

  test('カードの上の赤い字', () {
    for (final isDark in [false, true]) {
      expect(_ratio(AppTheme.dangerText(isDark), AppTheme.cardColor(isDark)),
          greaterThanOrEqualTo(4.5));
    }
  });

  test('ホームと紫の背景の字', () {
    final pairs = <String, (Color, Color)>{
      '連続日数': (AppTheme.popPinkText, Colors.white),
      for (final isDark in [false, true])
        for (final (name, bg) in [
          ('カード', AppTheme.cardColor(isDark)),
          ('画面', isDark ? AppTheme.darkBg : AppTheme.lightBg),
        ])
          '補足の字 $name $isDark': (AppTheme.subTextColor(isDark), bg),
      '紫のボタンと、白の上の紫の字': (AppTheme.popGrape, Colors.white),
      '選んだ日（ダーク）': (
        AppTheme.darkTheme.colorScheme.onPrimary,
        AppTheme.darkTheme.colorScheme.primary
      ),
      '検索の選んでいる側（ダーク）': (
        Colors.black,
        AppTheme.darkTheme.colorScheme.secondary
      ),
      for (final c in [
        AppTheme.menuCalendar,
        AppTheme.menuReview,
        AppTheme.menuSearch,
        AppTheme.menuStamps,
        ...AppTheme.headerGradient,
      ])
        '明るい色 $c': (AppTheme.inkOnPop, c),
      // 端の色だけでなく、間の色も見る
      for (final (name, g) in [
        ('スタンプと 1 年', AppTheme.stampsGradient),
        ('まち', AppTheme.townGradient),
        ('ふりかえり', AppTheme.reviewGradient),
        ('案内 1', AppTheme.headerGradient),
        ('案内 3', AppTheme.onboardLastGradient),
      ])
        for (final t in [0.0, 0.25, 0.5, 0.75, 1.0]) ...{
          '$name $t': (AppTheme.inkOnPop, Color.lerp(g[0], g[1], t)!),
          for (final isDark in [false, true])
            '$name の見出し $t $isDark': (
              AppTheme.headerText(isDark),
              Color.lerp(AppTheme.dimForDark(g, isDark)[0],
                  AppTheme.dimForDark(g, isDark)[1], t)!
            ),
        },
      for (final isDark in [false, true]) ...{
        for (final (name, c) in [
          ('日記の数', AppTheme.statEntries(isDark)),
          ('連続', AppTheme.statStreak(isDark)),
          ('今月', AppTheme.statMonth(isDark)),
          ('文字数', AppTheme.statChars(isDark)),
        ])
          'ふりかえりの$name $isDark': (c, AppTheme.cardColor(isDark)),
        'タグ $isDark': (AppTheme.stampsTitle(isDark), AppTheme.tagBg(isDark)),
        'お題 $isDark': (AppTheme.promptText(isDark), AppTheme.promptBg(isDark)),
        'お題の見出し $isDark': (
          AppTheme.promptLabel(isDark),
          AppTheme.promptBg(isDark)
        ),
        'お題の補足 $isDark': (
          AppTheme.promptSub(isDark),
          AppTheme.promptBg(isDark)
        ),
        'スタンプ $isDark': (
          AppTheme.stampsTitle(isDark),
          AppTheme.stampsBg(isDark)
        ),
        for (final c in AppTheme.purpleGradient(isDark))
          '紫の背景の説明 $c': (Color.alphaBlend(Colors.white70, c), c),
      },
    };
    pairs.forEach((name, p) =>
        expect(_ratio(p.$1, p.$2), greaterThanOrEqualTo(4.5), reason: name));
  });

  final sources = [
    for (final dir in ['lib/screens', 'lib/widgets'])
      ...Directory(dir)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')),
  ];

  test('画面で、読めない組み合わせの色をじかに使っていない', () {
    final bad = RegExp(r'Colors\.(red|green|orange)(Accent)?\s*[,;:)]');
    for (final f in sources) {
      expect(bad.allMatches(f.readAsStringSync()), isEmpty, reason: f.path);
    }
  });

  test('色つきの見出しの画面で、字や印の色に白をじかに使っていない', () {
    final bad = RegExp(r'(\bcolor|iconEnabledColor): Colors\.white(70)?\s*[,)]');
    for (final name in [
      'stamps',
      'diary_town',
      'stats',
      'year_review',
      'onboarding'
    ]) {
      final f = File('lib/screens/${name}_screen.dart');
      expect(bad.allMatches(f.readAsStringSync()), isEmpty, reason: f.path);
    }
  });

  test('「削除する」ボタンは、どれも赤いボタンにしている', () {
    final button =
        RegExp(r'style: AppTheme\.dangerButton,\s*child: RubyText\(l10n\.delete\)');
    var count = 0;
    for (final f in sources) {
      final text = f.readAsStringSync();
      final all = 'Text(l10n.delete)'.allMatches(text).length;
      expect(button.allMatches(text).length, all, reason: f.path);
      count += all;
    }
    expect(count, greaterThan(0));
  });
}
