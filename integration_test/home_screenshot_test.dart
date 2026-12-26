import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:diary_app/l10n/app_localizations.dart';
import 'package:diary_app/models/diary_entry.dart';
import 'package:diary_app/screens/calendar_screen.dart';
import 'package:diary_app/screens/diary_town_screen.dart';
import 'package:diary_app/screens/home_screen.dart';
import 'package:diary_app/screens/lock_screen.dart';
import 'package:diary_app/screens/onboarding_screen.dart';
import 'package:diary_app/screens/past_today_screen.dart';
import 'package:diary_app/screens/random_screen.dart';
import 'package:diary_app/screens/search_screen.dart';
import 'package:diary_app/screens/settings_screen.dart';
import 'package:diary_app/screens/stamps_screen.dart';
import 'package:diary_app/screens/stats_screen.dart';
import 'package:diary_app/screens/year_review_screen.dart';
import 'package:diary_app/services/database_service.dart';
import 'package:diary_app/utils/constants.dart';
import 'package:diary_app/widgets/celebration.dart';

import 'package:diary_app/main.dart' as app;

/// ホーム画面（トップ）の実機レンダリングを撮る。
/// Codespace 退役後、実画面の見た目を自分で確認できる経路がこれ 1 本しかない。
/// 言語とテーマは --dart-define=LOCALE=ja|en / THEME=light|dark で切り替える
/// （main() が Hive のアダプタを登録するので 1 プロセスで 1 回しか起動できない）。
const String kTheme = String.fromEnvironment('THEME', defaultValue: 'light');
const String kLocale = String.fromEnvironment('LOCALE', defaultValue: 'ja');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ホーム（$kLocale / $kTheme）を撮る', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale', kLocale);
    await prefs.setString('theme_mode', kTheme);
    await prefs.setBool('onboarding_done', true);

    app.main();

    // 広告やアニメーションで pumpAndSettle が返らないことがあるため固定 pump
    final home = find.byType(HomeScreen);
    final deadline = DateTime.now().add(const Duration(seconds: 90));
    while (DateTime.now().isBefore(deadline) && home.evaluate().isEmpty) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    // 何が出ていても必ず 1 枚撮る。ホームに辿り着けなかったときこそ
    // 画面を見たいので、検査より先に撮る。
    await binding.convertFlutterSurfaceToImage();
    await tester.pump(const Duration(seconds: 1));
    await binding.takeScreenshot('home_${kLocale}_$kTheme');

    expect(home, findsOneWidget, reason: 'ホームに辿り着けていない');

    if (kLocale == 'ja') {
      expect(find.byKey(const Key('home_kids_site')), findsOneWidget,
          reason: 'ホームに学習サイトへの導線が出ていない');
      expect(find.text('さんすう しょうぎ そら'), findsOneWidget);

      // API 30 以降は AndroidManifest の <queries> が無いと解決先が見えず
      // false になる。タップしても開かない状態で出荷しないための実機検査。
      expect(await canLaunchUrl(Uri.parse(AppConstants.kidsSiteUrl)), isTrue,
          reason: 'canLaunchUrl が false。<queries> の宣言を確認する');
    } else {
      // 中身が日本語のみのサイトなので、日本語以外では出さない
      expect(find.byKey(const Key('home_kids_site')), findsNothing);
      // app_flow_test が最初に探すのと同じ文言。ここで見つかるなら
      // 英語表示そのものは壊れていない。
      expect(find.textContaining('Write today'), findsOneWidget);
    }

    // 1 件だけ消す: 今日の日記を開く → 削除ボタン → 確認 → 今日だけ消える
    final l10n = AppLocalizations.of(tester.element(home))!;
    final db = DatabaseService();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12);
    final yesterday = DateTime(now.year, now.month, now.day - 1, 12);
    for (final (date, text) in [
      (yesterday, kLocale == 'ja' ? '図書館で本を 2 冊借りた。' : 'Borrowed two books.'),
      (today, kLocale == 'ja' ? '公園を散歩した。空がきれいだった。' : 'Took a walk in the park.'),
    ]) {
      await db.insertEntry(DiaryEntry(
          id: DiaryEntry.generateId(date), date: date, content: text));
    }

    Future<void> until(bool Function() done, String what) async {
      final end = DateTime.now().add(const Duration(seconds: 30));
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 500));
        if (done()) return;
      }
      await binding.takeScreenshot('delete_stuck_${kLocale}_$kTheme');
      fail('時間切れ: $what');
    }

    // 画面が切り替わる途中のタップは落ちることがあるので、開くまで押し直す
    Future<void> tapUntil(Finder target, Finder next, String what) async {
      for (var i = 0; i < 4 && next.evaluate().isEmpty; i++) {
        if (target.evaluate().isEmpty) break;
        await tester.ensureVisible(target);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(target, warnIfMissed: false);
        for (var j = 0; j < 12 && next.evaluate().isEmpty; j++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
      }
      await until(() => next.evaluate().isNotEmpty, what);
      await tester.pump(const Duration(seconds: 1));
    }

    // 紫の背景の画面も撮る
    for (final (label, screen, name) in [
      (l10n.calendar, CalendarScreen, 'calendar'),
      (l10n.search, SearchScreen, 'search'),
      (l10n.pastToday, PastTodayScreen, 'past_today'),
      (l10n.random, RandomScreen, 'random'),
      (l10n.settings, SettingsScreen, 'settings'),
    ]) {
      final page = find.byType(screen);
      await tapUntil(find.text(label), page, '$name が開かない');
      await tester.pump(const Duration(seconds: 1));
      await binding.takeScreenshot('${name}_${kLocale}_$kTheme');
      Navigator.of(tester.element(page)).pop();
      await until(() => page.evaluate().isEmpty, '$name から戻らない');
    }

    Future<void> shotAndPop(Finder page, String name) async {
      await tester.pump(const Duration(seconds: 1));
      await binding.takeScreenshot('${name}_${kLocale}_$kTheme');
      Navigator.of(tester.element(page)).pop();
      await until(() => page.evaluate().isEmpty, '$name から戻らない');
    }

    // カレンダーで今日以外を選んだとき（「今日」の印が見える）
    final calendar = find.byType(CalendarScreen);
    await tapUntil(find.text(l10n.calendar), calendar, 'カレンダーが開かない');
    await tester.tap(find.text(now.day == 15 ? '16' : '15').first);
    await shotAndPop(calendar, 'calendar_other_day');

    // 検索の結果
    final search = find.byType(SearchScreen);
    await tapUntil(find.text(l10n.search), search, '検索が開かない');
    await tester.enterText(
        find.byType(TextField).first, kLocale == 'ja' ? '散歩' : 'walk');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.bySubtype<FilledButton>().first);
    final hit = find.textContaining(kLocale == 'ja' ? '空がきれい' : 'in the park',
        findRichText: true);
    await until(() => hit.evaluate().isNotEmpty, '検索の結果が出ない');
    FocusManager.instance.primaryFocus?.unfocus();
    await shotAndPop(search, 'search_result');

    // 日記がある「過去の今日」。去年の分は撮ったら消す
    final lastYear = DateTime(now.year - 1, now.month, now.day, 12);
    await db.insertEntry(DiaryEntry(
        id: DiaryEntry.generateId(lastYear),
        date: lastYear,
        content: kLocale == 'ja' ? '初雪が降った。' : 'First snow of the year.',
        mood: '😆',
        tags: kLocale == 'ja' ? '冬,散歩' : 'winter,walk'));
    final pastToday = find.byType(PastTodayScreen);
    await tapUntil(find.text(l10n.pastToday), pastToday, '過去の今日が開かない');
    await shotAndPop(pastToday, 'past_today_entry');

    // 色つきの見出しの画面（去年の分があるうちに撮ると、年の切り替えも写る）
    for (final (screen, name) in <(Widget, String)>[
      (const StampsScreen(), 'stamps'),
      (const StatsScreen(), 'stats'),
      (const DiaryTownScreen(), 'town'),
      (const YearReviewScreen(), 'year_review'),
    ]) {
      unawaited(Navigator.of(tester.element(home))
          .push(MaterialPageRoute<void>(builder: (_) => screen)));
      final page = find.byType(screen.runtimeType);
      await until(() => page.evaluate().isNotEmpty, '$name が開かない');
      await tester.pump(const Duration(seconds: 2));
      if (name == 'stats') {
        // 下のほうにあるタグも撮る
        await binding.takeScreenshot('${name}_${kLocale}_$kTheme');
        await tester.scrollUntilVisible(
            find.textContaining(kLocale == 'ja' ? '冬' : 'winter'), 250,
            scrollable: find
                .descendant(of: page, matching: find.byType(Scrollable))
                .first);
        await shotAndPop(page, 'stats_tags');
        continue;
      }
      await shotAndPop(page, name);
    }
    await db.delete(DiaryEntry.generateId(lastYear));

    // 初回の案内 3 枚
    unawaited(Navigator.of(tester.element(home)).push(
        MaterialPageRoute<void>(builder: (_) => const OnboardingScreen())));
    final guide = find.byType(OnboardingScreen);
    for (final (i, title) in [
      l10n.onboard1Title,
      l10n.onboard2Title,
      l10n.onboard3Title,
    ].indexed) {
      await until(() => find.text(title).evaluate().isNotEmpty, '案内 ${i + 1} が出ない');
      // 点の動きが終わるまで描く
      for (var j = 0; j < 6; j++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      final dots = find.descendant(
          of: guide, matching: find.byType(AnimatedContainer));
      final widths = [
        for (var j = 0; j < 3; j++) tester.getSize(dots.at(j)).width
      ];
      for (var j = 0; j < 3; j++) {
        if (j != i) {
          expect(widths[i], greaterThan(widths[j]), reason: '案内 ${i + 1} の点');
        }
      }
      if (i == 2) {
        await shotAndPop(guide, 'onboard3');
      } else {
        await binding.takeScreenshot('onboard${i + 1}_${kLocale}_$kTheme');
        await tester.tap(find.text(l10n.onboardNext));
      }
    }

    // ロック画面（認証は呼ばない）
    unawaited(Navigator.of(tester.element(home)).push(MaterialPageRoute<void>(
        builder: (_) => LockScreen(onUnlock: (_) async {}))));
    final lock = find.byType(LockScreen);
    await until(() => lock.evaluate().isNotEmpty, 'ロック画面が開かない');
    await shotAndPop(lock, 'lock');

    // 記録したときのお祝い
    unawaited(showCelebration(tester.element(home),
        title: l10n.celebrateTitle,
        streakLine: l10n.celebrateStreak(3),
        stampLine: l10n.celebrateStampGet('🌱')));
    final party = find.text(l10n.celebrateTitle);
    // 1.8 秒で消えるので、until（0.5 秒きざみ）ではなく細かく進める
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(party, findsOneWidget, reason: 'お祝いが出ない');
    await binding.takeScreenshot('celebration_${kLocale}_$kTheme');
    await until(() => party.evaluate().isEmpty, 'お祝いが消えない');

    final button = find.text(l10n.deleteEntryTitle);
    final dialog = find.byType(AlertDialog);
    await tapUntil(
        find.text('＋ ${l10n.writeTodayButton}'), button, '削除ボタンが出ない');
    await tester.ensureVisible(button);
    await tester.pump(const Duration(seconds: 1));
    await binding.takeScreenshot('delete_button_${kLocale}_$kTheme');

    await tapUntil(button, dialog, '確認が出ない');
    await binding.takeScreenshot('delete_confirm_${kLocale}_$kTheme');

    // やめたら消えない
    await tester.tap(find.text(l10n.cancel));
    await until(() => dialog.evaluate().isEmpty, '確認が閉じない');
    expect((await db.getAllEntries()).length, 2);

    await tapUntil(button, dialog, '確認が出ない（2 回目）');
    await tester.tap(find.text(l10n.delete));
    await until(() => button.evaluate().isEmpty, 'ホームへ戻らない');
    expect((await db.getAllEntries()).map((e) => e.id),
        [DiaryEntry.generateId(yesterday)],
        reason: '今日だけが消えるはず');
    await tester.pump(const Duration(seconds: 1));
    await binding.takeScreenshot('delete_done_${kLocale}_$kTheme');

    // 設定の「全データ削除」と、消したあとのお知らせの読みやすさを撮る
    final deleteAll = find.text(l10n.deleteAllData);
    await tapUntil(
        find.text(l10n.settings), find.byType(SettingsScreen), '設定が開かない');
    await tester.scrollUntilVisible(deleteAll, 250,
        scrollable: find.byType(Scrollable).last);
    await tester.pump(const Duration(seconds: 1));
    await binding.takeScreenshot('settings_delete_${kLocale}_$kTheme');
    await tapUntil(deleteAll, dialog, '全データ削除の確認が出ない');
    await tester.tap(find.widgetWithText(FilledButton, l10n.delete));
    await until(
        () => find.text(l10n.deleteSuccess).evaluate().isNotEmpty, 'お知らせが出ない');
    await tester.pump(const Duration(seconds: 1));
    await binding.takeScreenshot('notice_${kLocale}_$kTheme');
    expect(await db.getAllEntries(), isEmpty);

    // 撮影用に書いた日記と設定を端末に残さない。
    await db.deleteAllEntries();
    await prefs.remove('deleted_entries');
    await prefs.remove('locale');
    await prefs.remove('theme_mode');
  });
}
