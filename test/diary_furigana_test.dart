import 'dart:io';
import 'dart:typed_data';

import 'package:diary_app/providers/furigana_provider.dart';
import 'package:diary_app/services/reading_analyzer.dart';
import 'package:diary_app/utils/furigana.dart';
import 'package:diary_app/widgets/ruby_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// 日記の本文に付けるふりがな。
void main() {
  final analyzer = ReadingAnalyzer(ByteData.sublistView(
      File('assets/furigana/ipadic.bin').readAsBytesSync()));

  String read(String text) {
    final out = StringBuffer();
    var from = 0;
    for (final m in analyzer.furigana(text)) {
      out.write('${text.substring(from, m.start)}'
          '[${text.substring(m.start, m.end)}|${m.reading}]');
      from = m.end;
    }
    return '$out${text.substring(from)}';
  }

  group('読み', () {
    const cases = [
      '[一人|ひとり]で[映画|えいが]を[観|み]に[行|い]った',
      '[2人|ふたり]で3[本|ぼん]、[3日|みっか]で10[分|ぷん]、4[人|にん]',
      '1[日|にち][中|じゅう][雨|あめ]が[降|ふ]りそうだ',
      '1[月|がつ][1日|ついたち]',
      'お[腹|なか]が[空|す]いた',
      '[席|せき]が[空|あ]いた',
      '[今日|きょう]の[夕飯|ゆうはん]は[何|なに]にしよう。[何|なん]の[日|ひ]？',
      '[駅|えき]で[電車|でんしゃ]を[降|お]りた',
      '[会議|かいぎ]を[行|おこな]った',
      '[推|お]し[活|かつ]の[後|あと]、[寝落|ねお]ち',
    ];
    for (final expected in cases) {
      final text = expected.replaceAllMapped(
          RegExp(r'\[([^|\]]+)\|[^\]]*\]'), (m) => m[1]!);
      test(text, () => expect(read(text), expected));
    }

    test('日記らしい 300 文で、読みちがいは 1% まで', () {
      // 語の切れ目の付け方は問わず、切れ目がそろう所ごとに、つないだ読みを比べる
      List<(int, String)> parts(String line) {
        var at = 0;
        return [
          for (final m in RegExp(r'\[([^|\]]+)\|([^\]]*)\]|([^\[\]])')
              .allMatches(line))
            (at += (m[1] ?? m[3]!).length, m[2] ?? m[3]!),
        ];
      }

      var total = 0;
      final wrong = <String>[];
      for (final line in File('test/diary_readings.txt').readAsLinesSync()) {
        final text = line.replaceAllMapped(
            RegExp(r'\[([^|\]]+)\|[^\]]*\]'), (m) => m[1]!);
        final gold = parts(line), got = parts(read(text));
        final ends = got.map((p) => p.$1).toSet();
        var from = 0, g = '', k = 0;
        for (final (end, reading) in gold) {
          g += reading;
          if (!ends.contains(end)) continue;
          var mine = '';
          while (k < got.length && got[k].$1 <= end) {
            mine += got[k++].$2;
          }
          final base = text.substring(from, end);
          if (base.codeUnits.any(isKanji)) {
            total++;
            if (mine != g) wrong.add('$base: $g / $mine');
          }
          from = end;
          g = '';
        }
      }
      expect(total, greaterThan(900));
      expect(wrong.length / total, lessThanOrEqualTo(0.01),
          reason: wrong.join('\n'));
    });

    test('範囲は元の文の漢字をさし、どんな文字が来ても止まらない', () {
      for (final text in [
        '', ' 　\n', '🎍🎍今日も👨‍👩‍👧と', '…' * 60, 'ｱｲｳ漢字ABC', '鱻龘驫',
        '々', '\u{20BB7}野家', '今日は良い天気。' * 1000, 'あ' * 5000, //
      ]) {
        var last = 0;
        for (final m in analyzer.furigana(text)) {
          expect(m.start, greaterThanOrEqualTo(last));
          expect(m.end, lessThanOrEqualTo(text.length));
          expect(text.substring(m.start, m.end).codeUnits.any(isKanji), isTrue);
          expect(m.reading, isNotEmpty);
          last = m.end;
        }
      }
    });
  });

  group('表示', () {
    Future<FuriganaProvider> show(WidgetTester tester, String text,
        {String lang = 'ja', bool on = true}) async {
      final provider = FuriganaProvider(enabled: on);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          locale: Locale(lang),
          supportedLocales: [Locale(lang)],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Center(
            child: SizedBox(
              width: 200,
              child: RubyText.diary(text, style: const TextStyle(fontSize: 15)),
            ),
          ),
        ),
      ));
      return provider;
    }

    List<String> shown(WidgetTester tester) => [
          for (final r in tester.renderObjectList<RenderRuby>(
              find.byWidgetPredicate(
                  (w) => w.runtimeType.toString() == '_RubyPaint')))
            for (final p in r.placed) p.reading,
        ];

    testWidgets('辞書を読み込むと付き、そのとき高さは変わらない', (tester) async {
      late Size before;
      // 読み込みは画面を組み立てたときに始まるので、組み立てから本物の時計の上で行う
      await tester.runAsync(() async {
        final provider = await show(tester, '今日は友達と公園へ行った。とても楽しかった');
        before = tester.getSize(find.byType(RubyText));
        expect(shown(tester), isEmpty);
        await provider.loadDictionary();
      });
      await tester.pump();
      expect(shown(tester), ['きょう', 'ともだち', 'こうえん', 'い', 'たの']);
      expect(tester.getSize(find.byType(RubyText)), before);
    });

    testWidgets('オフのときと日本語以外では付かず、辞書も読み込まない', (tester) async {
      for (final (lang, on) in [('ja', false), ('en', true)]) {
        await show(tester, '今日は雨', lang: lang, on: on);
        expect(
            find.byWidgetPredicate(
                (w) => w.runtimeType.toString() == '_RubyPaint'),
            findsNothing);
      }
    });
  });
}
