import 'dart:io';

import 'package:diary_app/utils/constants.dart';
import 'package:flutter_test/flutter_test.dart';

/// 設定画面に出すバージョンが、リリースしたものと同じか。
/// v1.0.45 を出したあとも設定には 1.0.38 と出ていた（2026-12-23 に気づいた）。
void main() {
  test('設定に出すバージョンは pubspec.yaml と同じ', () {
    final version = RegExp(r'^version:\s*([\d.]+)', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())!
        .group(1);
    expect(AppConstants.appVersion, version);
  });
}
