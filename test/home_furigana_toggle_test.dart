import 'package:diary_app/l10n/app_localizations.dart';
import 'package:diary_app/models/diary_entry.dart';
import 'package:diary_app/providers/furigana_provider.dart';
import 'package:diary_app/providers/theme_provider.dart';
import 'package:diary_app/screens/home_screen.dart';
import 'package:diary_app/services/database_service.dart';
import 'package:diary_app/utils/constants.dart';
import 'package:diary_app/widgets/ruby_text.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ホーム画面だけで、ふりがなを入れたり切ったりできること。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const toggle = Key('home_furigana_toggle');

  setUpAll(() async {
    Hive.registerAdapter(DiaryEntryAdapter());
    await Hive.openBox<DiaryEntry>('diaries', bytes: Uint8List(0));
    final db = DatabaseService();
    await db.initDatabase();
    // 連続日数の札も並ぶ状態にする
    final now = DateTime.now();
    await db.insertEntry(DiaryEntry(
        id: DiaryEntry.generateId(now), date: now, content: 'content'));
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // 返事が無いと、起動時の年齢の問い合わせが 30 秒待ち続ける
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.diary.daily/age_signals'), (_) async => null);
  });
  tearDownAll(() async => Hive.close());

  Future<void> open(WidgetTester tester,
      {String lang = 'ja', double width = 360, double scale = 1}) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => FuriganaProvider()),
      ],
      child: MaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const HomeScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Iterable<RenderRuby> rubies(WidgetTester tester) =>
      tester.allRenderObjects.whereType<RenderRuby>();

  testWidgets('最初から付いていて、ホームのボタンで消え、もう一度で付く', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    Future<void> check({required bool on}) async {
      expect(rubies(tester).isNotEmpty, on);
      expect(
          tester.getSemantics(find.byKey(toggle)),
          isSemantics(
              label: 'ふりがな',
              hasToggledState: true,
              isToggled: on,
              hasTapAction: true));
    }

    await check(on: true);
    expect(tester.getSize(find.byKey(toggle)).height, greaterThanOrEqualTo(48));
    for (final on in [false, true]) {
      await tester.tap(find.byKey(toggle));
      await tester.pumpAndSettle();
      await check(on: on);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AppConstants.prefFurigana), on);
    }
    handle.dispose();
  });

  testWidgets('日本語以外の画面には出さない', (tester) async {
    await open(tester, lang: 'en');
    expect(find.byKey(toggle), findsNothing);
  });

  testWidgets('狭い画面と大きな文字でも、メニューの名前が「…」で切れない', (tester) async {
    for (final lang in ['ja', 'en']) {
      for (final scale in [1.0, 1.3]) {
        await open(tester, lang: lang, width: 320, scale: scale);
        final l10n = AppLocalizations.of(tester.element(find.byType(HomeScreen)))!;
        for (final name in [l10n.calendar, l10n.reviewTitle, l10n.stampsMenu]) {
          final text = tester.renderObject<RenderParagraph>(find.descendant(
              of: find.text(name), matching: find.byType(RichText)));
          expect(text.size.width + 0.5,
              greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity)),
              reason: '$lang $scale 倍「$name」');
        }
      }
    }
  });
}
