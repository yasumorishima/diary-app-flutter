// 1 行 1 文のファイルに読みを付け、`[漢字|読み]` の形で書き出す（確かめる用）。
//   dart run tool/furigana_dict/dump.dart <辞書> <文のファイル>
import 'dart:io';
import 'dart:typed_data';

import 'package:diary_app/services/reading_analyzer.dart';
import 'package:diary_app/utils/furigana.dart';

void main(List<String> args) {
  final bytes = ByteData.sublistView(File(args[0]).readAsBytesSync());
  final watch = Stopwatch()..start();
  final analyzer = ReadingAnalyzer(bytes);
  stderr.writeln('load ${watch.elapsedMilliseconds}ms');
  final lines = File(args[1]).readAsLinesSync();
  watch.reset();
  final out = StringBuffer();
  for (final line in lines) {
    var from = 0;
    for (final Furigana m in analyzer.furigana(line)) {
      out.write('${line.substring(from, m.start)}'
          '[${line.substring(m.start, m.end)}|${m.reading}]');
      from = m.end;
    }
    out.writeln(line.substring(from));
  }
  final chars = lines.fold(0, (sum, l) => sum + l.length);
  stderr.writeln('$chars chars ${watch.elapsedMilliseconds}ms');
  stdout.write(out);
}
