import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/constants.dart';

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
}
