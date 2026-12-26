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

  test('「削除する」ボタンは、どれも赤いボタンにしている', () {
    final button =
        RegExp(r'style: AppTheme\.dangerButton,\s*child: Text\(l10n\.delete\)');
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
