// README 用の撮影専用エントリ（コミットしない）
import 'package:material_ui/material_ui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/diary_entry.dart';
import 'models/program_session.dart';
import 'utils/constants.dart';
import 'main.dart' as app;

const _ja = [
  ['😆', '友だちとカラオケ。声がかれるまで歌った🎤', 'あそび'],
  ['🙂', '朝ごはんにホットケーキを焼いた。ふわふわ！', 'ごはん'],
  ['😐', 'ふつうの一日。早めに寝る。', ''],
  ['🙂', '近所の公園を散歩。いちょうが真っ黄色だった🍂', 'さんぽ'],
  ['😆', '推しのライブ配信を見た。最高すぎる…！', '推し'],
  ['😢', '雨で予定が流れた。でも家でゆっくりできた', ''],
  ['🙂', 'カフェで新作ラテ。ちょっと甘めだった☕', 'カフェ'],
  ['😆', '久しぶりに家族でごはん。笑いっぱなし', '家族,ごはん'],
  ['😠', '電車が遅れて会議にギリギリ。走った…', 'しごと'],
  ['🙂', '本を一冊読み終えた。いい話だった📚', '読書'],
  ['😐', '洗濯と掃除でおわった日', ''],
  ['😆', 'ずっと行きたかったパン屋さんにやっと行けた🥐', 'ごはん,さんぽ'],
  ['🙂', 'ストレッチを始めて3日目。続いてる', '運動'],
  ['😢', 'ちょっと疲れ気味。今日は早く寝よう', ''],
  ['🙂', '鍋の季節。白菜がおいしい', 'ごはん'],
];

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final q = Uri.base.queryParameters;
  final prefs = await SharedPreferences.getInstance();
  if (q['fresh'] != '1') {
    await prefs.setBool(AppConstants.prefOnboardingDone, true);
  }
  if (q['furigana'] == '0') await prefs.setBool(AppConstants.prefFurigana, false);
  if (q['lang'] != null) await prefs.setString('locale', q['lang']!);
  await Hive.initFlutter();
  Hive.registerAdapter(DiaryEntryAdapter());
  Hive.registerAdapter(ProgramSessionAdapter());
  final box = await Hive.openBox<DiaryEntry>('diaries');
  if (q['seed'] == '1') {
    await box.clear();
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    // 直近13日連続（昨日まで）＋それ以前にぽつぽつ16日 = 29件
    final days = <int>[for (var i = 1; i <= 13; i++) i, 15, 16, 18, 20, 21, 23, 26, 27, 29, 31, 33, 34, 36, 38, 40, 43];
    for (var k = 0; k < days.length; k++) {
      final d = d0.subtract(Duration(days: days[k]));
      final s = _ja[k % _ja.length];
      final e = DiaryEntry(id: DiaryEntry.generateId(d), date: d, content: s[1], mood: s[0], tags: s[2], createdAt: d, updatedAt: d);
      await box.put(e.id, e);
    }
    if (q['town'] == '1') {
      const more = ['久しぶりに会えてうれしかった。帰り道もずっと話していて、気づいたら終電ぎりぎり。', '夜は窓を開けて、虫の声を聞きながらゆっくりした。明日もいい日になりますように。', '写真もたくさん撮った。あとで見返すのが楽しみ。'];
      var r = 7;
      int rnd(int n) { r = (r * 48271) % 2147483647; return r % n; }
      const rate = [45, 50, 62, 70, 55, 40, 72, 85, 62, 74, 60, 80];
      for (var d = DateTime(d0.year); d.isBefore(d0.subtract(const Duration(days: 44))); d = DateTime(d.year, d.month, d.day + 1)) {
        if (rnd(100) >= rate[d.month - 1]) continue;
        final s = _ja[rnd(_ja.length)];
        var c = s[1];
        for (var k = rnd(5); k > 0; k--) { c += more[rnd(3)]; }
        final e = DiaryEntry(id: DiaryEntry.generateId(d), date: d, content: c, mood: s[0], tags: s[2], createdAt: d, updatedAt: d);
        await box.put(e.id, e);
      }
    }
    final ago = DateTime(d0.year - 1, d0.month, d0.day);
    for (final e in [
      DiaryEntry(id: DiaryEntry.generateId(ago), date: ago, content: '日記アプリを始めてみた。三日坊主にならないといいな📖', mood: '🙂', tags: 'はじめて', createdAt: ago, updatedAt: ago),
    ]) { await box.put(e.id, e); }
    await prefs.setStringList(AppConstants.prefEarnedStamps, ['first', 'count10', 'streak3', 'streak7']);
  }
  app.main();
}
