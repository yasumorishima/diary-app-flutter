import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:diary_app/l10n/app_localizations.dart';
import 'package:diary_app/models/diary_entry.dart';
import 'package:diary_app/providers/theme_provider.dart';
import 'package:diary_app/screens/calendar_screen.dart';
import 'package:diary_app/services/database_service.dart';

/// カレンダーの日付を、アプリの言語で読み上げる。
///
/// table_calendar は locale を渡さないと英語で日付を作る。
/// 日本語表示なのに TalkBack が「Sunday, November 29, 2026」と読んでいた
/// （2026-12-03、README 用の撮影で気づいた）。
void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('calendar_locale');
    Hive.init(tempDir.path);
    Hive.registerAdapter(DiaryEntryAdapter());
    await DatabaseService().initDatabase();
    await initializeDateFormatting('ja_JP', null);
  });

  tearDownAll(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Future<void> pumpCalendar(WidgetTester tester, Locale locale) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CalendarScreen(),
      ),
    ));
    // 日記の読み込み（Hive の実ファイル）を待つ
    for (var i = 0; i < 20 && find.byType(TableCalendar).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.byType(TableCalendar), findsOneWidget);
  }

  testWidgets('日本語のときは日付を日本語で読む', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpCalendar(tester, const Locale('ja'));

    final now = DateTime.now();
    expect(find.bySemanticsLabel(RegExp('^.曜日, ${now.year}年${now.month}月${now.day}日\$')),
        findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'(Sunday|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday), ')),
        findsNothing);
    handle.dispose();
  });

  testWidgets('英語のときは英語のまま', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpCalendar(tester, const Locale('en'));

    expect(find.bySemanticsLabel(RegExp(r'^(Sunday|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday), ')),
        findsWidgets);
    handle.dispose();
  });

  // 日付の書式データが無い言語があると、カレンダーを開いた瞬間に落ちる
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('${locale.toLanguageTag()} でもカレンダーが開ける', (tester) async {
      await pumpCalendar(tester, locale);
      expect(tester.takeException(), isNull);
    });
  }
}
