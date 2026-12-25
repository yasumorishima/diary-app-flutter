import 'dart:typed_data';

import 'package:diary_app/l10n/app_localizations.dart';
import 'package:diary_app/models/diary_entry.dart';
import 'package:diary_app/providers/theme_provider.dart';
import 'package:diary_app/screens/write_screen.dart';
import 'package:diary_app/services/database_service.dart';
import 'package:diary_app/services/drive_backup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 「書く」画面から、開いている日の日記だけを消せること。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final db = DatabaseService();
  final day = DateTime(2026, 3, 5, 21);
  final other = DateTime(2026, 3, 6, 8);

  DiaryEntry entry(DateTime date) => DiaryEntry(
        id: DiaryEntry.generateId(date),
        date: date,
        content: 'content ${date.day}',
      );

  setUpAll(() async {
    Hive.registerAdapter(DiaryEntryAdapter());
    // ファイルに書くと testWidgets の擬似時間の中で終わらないので、メモリに置く
    await Hive.openBox<DiaryEntry>('diaries', bytes: Uint8List(0));
    await db.initDatabase();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await db.deleteAllEntries();
    await db.insertEntry(entry(day));
    await db.insertEntry(entry(other));
  });

  tearDownAll(() async {
    await Hive.close();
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

  Future<List<String>> ids() async =>
      (await db.getAllEntries()).map((e) => e.id).toList();

  testWidgets('deletes only the open day, after a confirmation',
      (tester) async {
    await open(tester, existing: entry(day));
    await tester.tap(find.text('Delete this entry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2026/3/5'), findsWidgets);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('open'), findsOneWidget, reason: '前の画面に戻っていない');
    expect(await ids(), ['2026-03-06']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('deleted_entries')!.single,
        startsWith('2026-03-05='));
  });

  testWidgets('an entry opened in another time zone deletes its own day',
      (tester) async {
    // 3/6 の日記を時差のある所で開くと、date は 3/5 の夜になる
    final shifted = DiaryEntry(
      id: '2026-03-06',
      date: DateTime(2026, 3, 5, 22),
      content: 'content 6',
    );
    await open(tester, existing: shifted);
    await tester.tap(find.text('Delete this entry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('The entry for 2026/3/6'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(await ids(), ['2026-03-05']);
  });

  testWidgets('an entry restored from a file is no longer remembered as deleted',
      (tester) async {
    final drive = DriveBackupService();
    await drive.rememberDeleted('2026-03-05');
    await drive.rememberDeleted('2026-03-06');
    await drive.forgetDeleted(['2026-03-05', '2026-01-01']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('deleted_entries')!.single,
        startsWith('2026-03-06='));
  });

  testWidgets('cancel keeps the entry', (tester) async {
    await open(tester, existing: entry(day));
    await tester.tap(find.text('Delete this entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(WriteScreen), findsOneWidget);
    expect(await ids(), ['2026-03-06', '2026-03-05']);
  });

  testWidgets('no delete button on a day without a saved entry',
      (tester) async {
    await open(tester);
    expect(find.text('Delete this entry'), findsNothing);
  });
}
