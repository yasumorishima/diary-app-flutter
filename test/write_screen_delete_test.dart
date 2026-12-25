import 'dart:io';

import 'package:diary_app/l10n/app_localizations.dart';
import 'package:diary_app/models/diary_entry.dart';
import 'package:diary_app/providers/theme_provider.dart';
import 'package:diary_app/screens/write_screen.dart';
import 'package:diary_app/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 「書く」画面から、開いている日の日記だけを消せること。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  final db = DatabaseService();
  final day = DateTime(2026, 3, 5, 21);
  final other = DateTime(2026, 3, 6, 8);

  DiaryEntry entry(DateTime date) => DiaryEntry(
        id: DiaryEntry.generateId(date),
        date: date,
        content: 'content ${date.day}',
      );

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('hive_write_delete');
    Hive.init(tempDir.path);
    Hive.registerAdapter(DiaryEntryAdapter());
    await db.initDatabase();
  });

  setUp(() async {
    await db.deleteAllEntries();
    await db.insertEntry(entry(day));
    await db.insertEntry(entry(other));
  });

  tearDownAll(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Future<void> open(WidgetTester tester, {DiaryEntry? existing}) async {
    // 下のほうのボタンまで一度に入る高さにする
    tester.view.physicalSize = const Size(1200, 3600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeProvider>(
        create: (_) => ThemeProvider(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) =>
                      WriteScreen(targetDate: day, existingEntry: existing),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<List<String>> ids(WidgetTester tester) async =>
      (await tester.runAsync(db.getAllEntries))!.map((e) => e.id).toList();

  testWidgets('deletes only the open day, after a confirmation',
      (tester) async {
    await open(tester, existing: entry(day));
    await tester.tap(find.text('Delete this entry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2026/3/5'), findsWidgets);

    // Hive はファイルに書くので、実時間で待つ
    await tester.runAsync(() async {
      await tester.tap(find.text('Delete'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();

    expect(find.text('open'), findsOneWidget, reason: '前の画面に戻っていない');
    expect(await ids(tester), ['2026-03-06']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('deleted_entries')!.single,
        startsWith('2026-03-05='));
  });

  testWidgets('cancel keeps the entry', (tester) async {
    await open(tester, existing: entry(day));
    await tester.tap(find.text('Delete this entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(WriteScreen), findsOneWidget);
    expect(await ids(tester), ['2026-03-06', '2026-03-05']);
  });

  testWidgets('no delete button on a day without a saved entry',
      (tester) async {
    await open(tester);
    expect(find.text('Delete this entry'), findsNothing);
  });
}
