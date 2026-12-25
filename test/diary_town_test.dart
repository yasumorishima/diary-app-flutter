import 'dart:io';
import 'dart:math' as math;

import 'package:diary_app/l10n/app_localizations.dart';
import 'package:diary_app/models/diary_entry.dart';
import 'package:diary_app/providers/theme_provider.dart';
import 'package:diary_app/screens/diary_town_screen.dart';
import 'package:diary_app/screens/write_screen.dart';
import 'package:diary_app/services/database_service.dart';
import 'package:diary_app/services/diary_town.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

DiaryEntry _entry(DateTime d, {String content = 'あ', String mood = '🙂', DateTime? updated}) =>
    DiaryEntry(
        id: '${DiaryEntry.generateId(d)}${updated ?? ''}',
        date: d,
        content: content,
        mood: mood,
        createdAt: d,
        updatedAt: updated ?? d);

void main() {
  group('DiaryTown', () {
    test('うるう年の全部の日が、重ならずに建つ', () {
      final days = [
        for (var d = DateTime(2028); d.year == 2028; d = DateTime(d.year, d.month, d.day + 1)) d
      ];
      final town = DiaryTown.build(2028, days.map(_entry));
      expect(town.blocks, hasLength(366));
      expect(town.blocks.map((b) => (b.x, b.y)).toSet(), hasLength(366));
      for (final b in town.blocks) {
        final island = town.islands[b.entry.date.month - 1];
        expect((b.x - island.x).abs() + DiaryTown.blockHalf,
            lessThanOrEqualTo(DiaryTown.islandWidth / 2));
        expect((b.y - island.y).abs() + DiaryTown.blockHalf,
            lessThanOrEqualTo(DiaryTown.islandDepth / 2));
      }
    });

    test('並びはカレンダーと同じ（日曜が左はし）', () {
      final town = DiaryTown.build(2026, [_entry(DateTime(2026, 12, 20)), _entry(DateTime(2026, 12, 26))]);
      final island = town.islands[11];
      expect(town.blocks[0].x - island.x, -3); // 日
      expect(town.blocks[1].x - island.x, 3); // 土
      expect(town.blocks[0].y, town.blocks[1].y);
    });

    test('ほかの年は入れず、同じ日は新しい方だけ、日付順にする', () {
      final d = DateTime(2026, 5, 3);
      final town = DiaryTown.build(2026, [
        _entry(DateTime(2026, 8, 1)),
        _entry(d, content: '新しい', updated: DateTime(2026, 5, 5)),
        _entry(d, content: '古い', updated: DateTime(2026, 5, 4)),
        _entry(DateTime(2025, 5, 3)),
      ]);
      expect(town.blocks.map((b) => b.entry.content), ['新しい', 'あ']);
    });

    test('たくさん書くほど高いが、上限は超えない', () {
      final hs = [0, 1, 20, 100, 500, 100000].map(DiaryTown.heightFor).toList();
      expect(hs.first, greaterThan(0.5));
      for (var i = 1; i < hs.length; i++) {
        expect(hs[i], greaterThanOrEqualTo(hs[i - 1]));
      }
      expect(hs.last, lessThanOrEqualTo(DiaryTown.maxHeight));
    });
  });

  group('TownProjection', () {
    final town = DiaryTown.build(2026, [
      for (var i = 0; i < 365; i++) _entry(DateTime(2026, 1, 1 + i), content: 'あ' * (i % 200)),
    ]);

    test('どの向きに回しても、まちは画面からはみ出さない', () {
      for (final size in const [Size(390, 420), Size(800, 200)]) {
        for (var k = 0; k < 24; k++) {
          for (final pitch in [TownCamera.minPitch, 0.75, TownCamera.maxPitch]) {
            final p = TownProjection(TownCamera(yaw: k * math.pi / 12, pitch: pitch), size.width, size.height);
            for (final b in town.blocks) {
              for (final z in [0.0, b.height]) {
                expect((const Offset(0, TownProjection.pinRoom) & Size(size.width, size.height - TownProjection.pinRoom))
                        .contains(p.project(b.x, b.y, z)), isTrue,
                    reason: '$size yaw $k pitch $pitch ${b.entry.date}');
              }
            }
          }
        }
      }
    });

    test('見えている面を押すと、必ずその日が選ばれる', () {
      bool covers(TownProjection p, TownBlock b, Offset at) {
        // 面を画面で塗ったときに at が入るか（判定とは別の方法＝三角形で確かめる）
        double side(Offset a, Offset b, Offset c) =>
            (b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx);
        bool tri(Offset a, Offset b, Offset c) {
          final s = [side(a, b, at), side(b, c, at), side(c, a, at)];
          return s.every((v) => v >= 0) || s.every((v) => v <= 0);
        }

        return p
            .boxFaces(b.x, b.y, DiaryTown.blockHalf, DiaryTown.blockHalf, 0, b.height)
            .any((f) => tri(f.a, f.b, f.c) || tri(f.a, f.c, f.d));
      }

      var hits = 0;
      for (final cam in const [
        TownCamera(),
        TownCamera(yaw: 0.6, pitch: 0.6, zoom: 2.5),
        TownCamera(yaw: 2.2, pitch: TownCamera.minPitch),
        TownCamera(yaw: -2.9, pitch: 1.4, zoom: 3),
      ]) {
        final p = TownProjection(cam, 390, 420);
        final order = p.backToFront(town.blocks);
        for (var x = 5.0; x < 390; x += 13) {
          for (var y = 5.0; y < 420; y += 13) {
            final at = Offset(x, y);
            // いちばん後に塗られた（＝見えている）ブロック
            final seen = order.lastIndexWhere((i) => covers(p, town.blocks[i], at));
            if (seen < 0) continue;
            hits++;
            expect(p.hitTest(town.blocks, at), order[seen], reason: '$at');
          }
        }
      }
      expect(hits, greaterThan(300));
    });

    test('大きくして見ている所は、回しても画面の真ん中に残る', () {
      const w = 390.0, h = 590.0;
      final b = town.blocks.first; // 1月1日
      var cam = const TownCamera(zoom: 4);
      final off = TownProjection.centerOf(w, h) - TownProjection(cam, w, h).project(b.x, b.y, 0);
      cam = cam.copyWith(pan: off);
      final before = TownProjection(cam, w, h).project(b.x, b.y, 0);
      for (var i = 0; i < 40; i++) {
        cam = cam.turn(-0.1, i.isEven ? 0.02 : -0.02, w, h);
        final at = TownProjection(cam, w, h).project(b.x, b.y, 0);
        expect((at - before).distance, lessThan(0.01), reason: '$i $at');
      }
    });

    test('何もない所を押しても選ばない', () {
      final p = TownProjection(const TownCamera(), 390, 420);
      expect(p.hitTest(town.blocks, const Offset(-200, -200)), isNull);
    });
  });

  group('DiaryTownScreen', () {
    late Directory tempDir;

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('diary_town');
      Hive.init(tempDir.path);
      Hive.registerAdapter(DiaryEntryAdapter());
      await DatabaseService().initDatabase();
      await initializeDateFormatting('ja_JP', null);
    });
    tearDownAll(() async {
      await Hive.close();
      await tempDir.delete(recursive: true);
    });

    Future<void> pump(WidgetTester tester, List<DiaryEntry> entries,
        {Locale locale = const Locale('ja'), double textScale = 1}) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(() async {
        final box = await DatabaseService().box;
        await box.clear();
        for (final e in entries) {
          await box.put(e.id, e);
        }
      });
      await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => ThemeProvider(),
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const DiaryTownScreen(),
        ),
      ));
      for (var i = 0; i < 20 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      // 建つ動きが終わる（動き続けて電池を使わない）
      await tester.pumpAndSettle();
    }

    final three = [
      _entry(DateTime(2025, 3, 1), content: 'さいしょ', mood: '😆'),
      _entry(DateTime(2025, 6, 1), content: 'まんなか', mood: ''),
      _entry(DateTime(2025, 9, 1), content: 'さいご', mood: '😢'),
    ];

    testWidgets('絵の中身を、前後のボタンと読み上げで全部たどれる', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, three);
      expect(find.bySemanticsLabel('2025年の日記のまち。ブロックは3こ'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('2025年9月1日.*かなしい.*さいご|2025年9月1日.*悲しい.*さいご')), findsOneWidget);

      await tester.tap(find.byTooltip('前の日記'));
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('2025年6月1日.*まんなか')), findsOneWidget);
      await tester.tap(find.byTooltip('前の日記'));
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('2025年3月1日.*さいしょ')), findsOneWidget);
      // はしでは押せない
      await tester.tap(find.byTooltip('前の日記'));
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('2025年3月1日.*さいしょ')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('ブロックを押すとその日が、カードを押すと日記が開く', (tester) async {
      await pump(tester, three);
      final canvas = find.byWidgetPredicate((w) => w is Semantics && w.properties.image == true);
      final size = tester.getSize(canvas);
      final p = TownProjection(const TownCamera(), size.width, size.height);
      final b = DiaryTown.build(2025, three).blocks[0];
      await tester.tapAt(tester.getTopLeft(canvas) + p.project(b.x, b.y, b.height / 2));
      await tester.pumpAndSettle();
      expect(find.textContaining('さいしょ'), findsOneWidget);

      await tester.tap(find.textContaining('さいしょ'));
      await tester.pumpAndSettle();
      expect(find.byType(WriteScreen), findsOneWidget);
    });

    testWidgets('別の日に移って保存したら、保存した日を見せる', (tester) async {
      await pump(tester, three);
      await tester.tap(find.textContaining('さいご'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final d = DateTime(2025, 9, 2);
        final box = await DatabaseService().box;
        final e = _entry(d, content: 'つぎの日', updated: DateTime.now());
        await box.put(e.id, e);
      });
      Navigator.of(tester.element(find.byType(WriteScreen))).pop(true);
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('つぎの日'), findsOneWidget);
    });

    testWidgets('横や低い角度に回しても、12か月の名前はブロックの上に札つきで書く', (tester) async {
      await pump(tester, three);
      final canvas = find.byWidgetPredicate((w) => w is Semantics && w.properties.image == true);
      for (final drag in const [Offset.zero, Offset(150, 0), Offset(0, -160)]) {
        await tester.drag(canvas, drag);
        await tester.pumpAndSettle();
        // 札（角丸）→ 文字 の組が、12 か月分
        var labels = paints;
        for (var m = 0; m < 12; m++) {
          labels = labels
            ..rrect()
            ..paragraph();
        }
        expect(find.descendant(of: canvas, matching: find.byType(CustomPaint)), labels);
      }
    });

    testWidgets('日記が無いときは、書いてみようと出す', (tester) async {
      await pump(tester, []);
      expect(find.text('日記がまだありません'), findsOneWidget);
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('${locale.toLanguageTag()}・小さい画面・文字2倍でもはみ出さない', (tester) async {
        tester.view
          ..physicalSize = const Size(320, 568)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pump(tester, three, locale: locale, textScale: 2);
        await tester.drag(find.byType(DiaryTownScreen), const Offset(80, -20));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('横向きでもはみ出さない', (tester) async {
      tester.view
        ..physicalSize = const Size(800, 360)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester, three);
      expect(tester.takeException(), isNull);
    });
  });
}
