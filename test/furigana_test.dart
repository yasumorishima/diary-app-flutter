import 'dart:convert';
import 'dart:io';

import 'package:diary_app/l10n/app_localizations.dart';
import 'package:diary_app/providers/furigana_provider.dart';
import 'package:diary_app/providers/theme_provider.dart';
import 'package:diary_app/screens/stamps_screen.dart';
import 'package:diary_app/services/streak_service.dart';
import 'package:diary_app/utils/constants.dart';
import 'package:diary_app/utils/furigana.dart';
import 'package:diary_app/widgets/ruby_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 日本語の決まった文（キー → 文）。
Map<String, String> _strings() {
  final arb = jsonDecode(File('lib/l10n/app_ja.arb').readAsStringSync())
      as Map<String, dynamic>;
  return {
    for (final e in arb.entries)
      if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String
  };
}

Widget _app(Widget child, {Key? key, bool on = true, String lang = 'ja', double? width}) {
  return ChangeNotifierProvider(
    key: key,
    create: (_) => FuriganaProvider(enabled: on),
    child: MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: const [Locale('ja'), Locale('en')],
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );
}

List<RenderRuby> _rubies(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderRuby>().toSet().toList();

void main() {
  group('読み', () {
    test('アプリの日本語の文は、すべての漢字に読みがある', () {
      final missing = <String>[];
      _strings().forEach((key, text) {
        final covered = <int>{
          for (final f in furiganaFor(text))
            for (var i = f.start; i < f.end; i++) i
        };
        for (var i = 0; i < text.length; i++) {
          if (isKanji(text.codeUnitAt(i)) && !covered.contains(i)) {
            missing.add('$key: 「${text[i]}」 ${annotate(text)}');
          }
        }
      });
      expect(missing, isEmpty,
          reason: 'lib/utils/furigana.dart の _phrases に読みを足す');
    });

    // 文を変えたら、読みを目で確かめてから test/furigana_readings.txt も直す
    test('読みが、確かめ済みの一覧と同じ', () {
      final actual = [
        for (final e in _strings().entries)
          '${e.key}\t${annotate(e.value).replaceAll('\n', '⏎')}'
      ];
      final expected =
          File('test/furigana_readings.txt').readAsLinesSync();
      expect(actual, expected);
    });

    test('日付と日数は、数で読みが変わる', () {
      expect(annotate('1月1日'), '1月(がつ){1日}(ついたち)');
      expect(annotate('1日つづいてる！'), '1日(にち)つづいてる！');
      expect(annotate('3日れんぞく'), '{3日}(みっか)れんぞく');
      expect(annotate('13日'), '13日(にち)');
      expect(annotate('20日'), '{20日}(はつか)');
      expect(annotate('2026年12月24日(木)'),
          '2026年(ねん)12月(がつ){24日}(にじゅうよっか)(木(もく))');
      expect(annotate('12/27 (日)'), '12/27 (日(にち))');
      expect(annotate('月'), '月(げつ)');
    });

    test('「日」は前後の語で読み分ける', () {
      expect(annotate('前の日'), '前(まえ)の日(ひ)');
      expect(annotate('前の日記'), '前(まえ)の日(にっ)記(き)');
      expect(annotate('書いた日が'), '書(か)いた日(ひ)が');
      expect(annotate('書いた日記'), '書(か)いた日(にっ)記(き)');
    });
  });

  group('表示', () {
    testWidgets('オフのときと日本語以外では、今までの Text のまま', (tester) async {
      await tester.pumpWidget(_app(const RubyText('日記を書く'), on: false));
      expect(_rubies(tester), isEmpty);
      final off = tester.getSize(find.text('日記を書く'));
      await tester.pumpWidget(_app(const Text('日記を書く'), on: false));
      expect(tester.getSize(find.text('日記を書く')), off);

      await tester
          .pumpWidget(_app(key: UniqueKey(), const RubyText('日記を書く'), lang: 'en'));
      await tester.pumpAndSettle();
      expect(_rubies(tester), isEmpty);
    });

    testWidgets('どの文も、幅と文字の大きさを変えて ふりがな同士・上の行と重ならない',
        (tester) async {
      for (final size in [10.0, 14.0, 22.0]) {
        for (final width in [70.0, 150.0, 320.0]) {
          await tester.pumpWidget(_app(
            key: UniqueKey(),
            width: width,
            SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final s in _strings().values)
                    RubyText(s, style: TextStyle(fontSize: size)),
                ],
              ),
            ),
          ));
          await tester.pump();
          final all = _rubies(tester);
          expect(all.length, greaterThan(200));
          for (final r in all) {
            final placed = r.placed;
            expect(placed, isNotEmpty);
            for (var i = 0; i < placed.length; i++) {
              final a = placed[i];
              // 上の部品にはみ出さない
              expect(a.rect.top, greaterThanOrEqualTo(-0.5), reason: a.reading);
              // 読めないほど縮めない
              expect(a.scale, greaterThan(0.6), reason: a.reading);
              for (final b in placed.skip(i + 1)) {
                expect(a.rect.deflate(0.1).overlaps(b.rect.deflate(0.1)), isFalse,
                    reason: '${a.reading} と ${b.reading}');
              }
              // 上の行の漢字（行の箱の真ん中から上下 0.46 字分）に重ならない
              for (final b in placed) {
                final glyph = Rect.fromCenter(
                    center: b.base.center,
                    width: b.base.width,
                    height: size * 0.92);
                expect(a.rect.deflate(0.1).overlaps(glyph), isFalse,
                    reason: '${a.reading} が漢字に重なる');
              }
            }
          }
        }
      }
    });

    testWidgets('1 行に収めて「…」で省いた所には付けない', (tester) async {
      await tester.pumpWidget(_app(
        width: 80,
        const RubyText('日記の内容を入力してください',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 16)),
      ));
      final r = _rubies(tester).single;
      for (final p in r.placed) {
        expect(p.rect.right, lessThanOrEqualTo(80 + 4));
      }
      expect(r.placed.length, lessThan(furiganaFor('日記の内容を入力してください').length));
    });

    testWidgets('読み上げには、もとの文だけが 1 回渡る', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(const RubyText('日記を書く')));
      expect(_rubies(tester).single.placed, isNotEmpty);
      expect(tester.getSemantics(find.text('日記を書く')).label, '日記を書く');
      expect(find.bySemanticsLabel(RegExp('にっき')), findsNothing);
      handle.dispose();
    });
  });

  testWidgets('いちばん狭い画面でも、スタンプの名前がカードからはみ出さない', (tester) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefEarnedStamps: [for (final s in StampService.all) s.id],
    });
    tester.view.physicalSize = const Size(320, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // 文字を大きくしている人の画面でも同じ
    for (final on in [false, true]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        await tester.pumpWidget(ChangeNotifierProvider(
          key: UniqueKey(),
          create: (_) => ThemeProvider(),
          child: _app(
            on: on,
            Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: const SizedBox(height: 1200, child: StampsScreen()),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(_rubies(tester).isNotEmpty, on);
        expect(tester.takeException(), isNull, reason: 'ふりがな $on 文字 $scale 倍');
      }
    }
  });

  test('設定は最初はオンで、オフにしたら次に開いてもオフのまま', () async {
    SharedPreferences.setMockInitialValues({});
    final p = FuriganaProvider();
    await p.initialize();
    expect(p.enabled, isTrue);
    await p.setEnabled(false);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.prefFurigana), isFalse);
    final next = FuriganaProvider();
    await next.initialize();
    expect(next.enabled, isFalse);
  });
}
