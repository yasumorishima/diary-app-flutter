import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/reading_analyzer.dart';
import '../utils/constants.dart';
import '../utils/furigana.dart';

/// 「ふりがな」を付けるかどうか。最初はオン。
/// 自分でオフにした人の設定は保存されているので、そのまま残る。
class FuriganaProvider with ChangeNotifier {
  FuriganaProvider({bool enabled = true}) : _enabled = enabled;

  bool _enabled;
  bool get enabled => _enabled;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(AppConstants.prefFurigana) ?? true;
    if (saved == _enabled) return;
    _enabled = saved;
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefFurigana, value);
  }

  ReadingAnalyzer? _analyzer;
  Future<void>? _loading;
  final Map<String, List<Furigana>> _diaryMarks = {};

  /// 日記の本文に付ける読み。辞書は初めて要るときに読み込み、
  /// 終わるまでは null（読み込めたら知らせる）。
  List<Furigana>? diaryMarks(String text) {
    final analyzer = _analyzer;
    if (analyzer == null) {
      loadDictionary();
      return null;
    }
    final known = _diaryMarks.remove(text);
    final marks = known ?? analyzer.furigana(text);
    // 最近使ったものだけ覚えておく
    if (_diaryMarks.length >= 200) _diaryMarks.remove(_diaryMarks.keys.first);
    return _diaryMarks[text] = marks;
  }

  Future<void> loadDictionary() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final data = await rootBundle.load('assets/furigana/ipadic.bin');
      // 組み立てに時間がかかるので、画面を止めないよう別の所で行う
      _analyzer = await compute(ReadingAnalyzer.new, data);
      notifyListeners();
    } catch (e) {
      // 読みが付かないだけで、日記は今までどおり読める
      debugPrint('furigana dictionary: $e');
    }
  }
}
