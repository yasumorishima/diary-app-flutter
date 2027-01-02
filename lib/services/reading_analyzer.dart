import 'dart:math' as math;
import 'dart:typed_data';

import '../utils/furigana.dart';
import 'reading_rules.dart';

/// 使う人が書いた文を語に分け、漢字の読みを決める。
///
/// 辞書（IPADIC）はアプリの中にあり、文は端末の外へ出ない。
/// 辞書の形は `tool/furigana_dict/build.py` が決めている。
class ReadingAnalyzer {
  ReadingAnalyzer(ByteData data) {
    if (data.getUint32(0) != 0x46524731) {
      throw const FormatException('furigana dictionary');
    }
    _size = data.getUint32(4, Endian.little);
    final count = data.getUint32(8, Endian.little);
    var offset = 12 + count * 4;
    final sections = <Uint8List>[];
    for (var i = 0; i < count; i++) {
      final length = data.getUint32(12 + i * 4, Endian.little);
      sections.add(data.buffer.asUint8List(data.offsetInBytes + offset, length));
      offset += length;
    }
    _readWords(sections[0], sections[1], _join(sections[2]), sections[3]);
    _pos = Uint16List.sublistView(_join(sections[4]));
    _cost = Int16List.sublistView(_join(sections[5]));
    final lengths = sections[6];
    _readingStart = Uint32List(lengths.length + 1);
    for (var i = 0; i < lengths.length; i++) {
      _readingStart[i + 1] = _readingStart[i] + lengths[i];
    }
    _readings = Uint8List.fromList(sections[7]);
    _rowOf = Uint16List(_size);
    for (var i = 0; i < _size; i++) {
      _rowOf[i] = sections[8][i * 2] | sections[8][i * 2 + 1] << 8;
    }
    _matrix = Int16List.sublistView(_join(sections[9]));
    final unknown = sections[10];
    int at(int i) =>
        (unknown[i * 2] | unknown[i * 2 + 1] << 8).toSigned(16);
    for (var i = 0; i < unknown.length ~/ 2; i += 3) {
      _unknown[at(i)].add((at(i + 1), at(i + 2)));
    }
  }

  late final int _size;
  late final Uint16List _chars;
  late final Uint32List _wordStart;
  late final Uint32List _entryStart;
  late final Uint16List _pos;
  late final Int16List _cost;
  late final Uint32List _readingStart;
  late final Uint8List _readings;
  late final Uint16List _rowOf;
  late final Int16List _matrix;
  final List<List<(int, int)>> _unknown = List.generate(11, (_) => []);

  /// 先頭の文字 → その文字で始まる語の範囲
  final Map<int, (int, int)> _first = {};

  static Uint16List _join(Uint8List planes) {
    final n = planes.length ~/ 2;
    final out = Uint16List(n);
    for (var i = 0; i < n; i++) {
      out[i] = planes[i] << 8 | planes[n + i];
    }
    return out;
  }

  void _readWords(
      Uint8List shared, Uint8List rest, Uint16List tail, Uint8List counts) {
    final n = shared.length;
    _wordStart = Uint32List(n + 1);
    _entryStart = Uint32List(n + 1);
    for (var i = 0; i < n; i++) {
      _wordStart[i + 1] = _wordStart[i] + shared[i] + rest[i];
      _entryStart[i + 1] = _entryStart[i] + counts[i];
    }
    final chars = _chars = Uint16List(_wordStart[n]);
    var from = 0;
    for (var i = 0; i < n; i++) {
      final start = _wordStart[i];
      for (var k = 0; k < shared[i]; k++) {
        chars[start + k] = chars[_wordStart[i - 1] + k];
      }
      for (var k = shared[i]; k < shared[i] + rest[i]; k++) {
        chars[start + k] = tail[from++];
      }
    }
    var begin = 0;
    for (var i = 1; i <= n; i++) {
      if (i == n || chars[_wordStart[i]] != chars[_wordStart[begin]]) {
        _first[chars[_wordStart[begin]]] = (begin, i);
        begin = i;
      }
    }
  }

  /// [text] を語に分ける。空白と改行はどの語にも入らない。
  List<Morpheme> analyze(String text) {
    final result = <Morpheme>[];
    var start = 0;
    for (var i = 0; i <= text.length; i++) {
      if (i == text.length || _isSpace(text.codeUnitAt(i))) {
        // とても長い一続きの文字でも、かかる時間が伸びすぎないようにする
        for (var s = start; s < i; s += _maxRun) {
          _analyzeRun(text, s, math.min(i, s + _maxRun), result);
        }
        start = i + 1;
      }
    }
    return result;
  }

  static const _maxRun = 2000;

  /// どの合計コストよりも大きい数（Web でも正しく扱える大きさにする）
  static const _far = 0x3fffffff;

  /// [text] の漢字に付ける読みを、前から順に返す。
  List<Furigana> furigana(String text) {
    final result = <Furigana>[];
    for (final m in applyReadingRules(analyze(text))) {
      final reading = m.reading;
      if (reading == null || reading.isEmpty) continue;
      if (reading.startsWith('*')) {
        result.add(Furigana(m.start, m.end, reading.substring(1)));
        continue;
      }
      var i = 0;
      for (final part in reading.split('/')) {
        while (!isKanji(m.surface.codeUnitAt(i))) {
          i++;
        }
        final from = i;
        while (i < m.surface.length && isKanji(m.surface.codeUnitAt(i))) {
          i++;
        }
        result.add(Furigana(m.start + from, m.start + i, part));
      }
    }
    return result;
  }

  static bool _isSpace(int c) =>
      c == 0x20 || c == 0x3000 || (c >= 0x09 && c <= 0x0D) || c == 0xA0;

  void _analyzeRun(String text, int from, int to, List<Morpheme> out) {
    final n = to - from;
    final chars = Uint16List(n);
    for (var i = 0; i < n; i++) {
      final c = text.codeUnitAt(from + i);
      // 辞書の英数字は全角
      chars[i] = c >= 0x21 && c <= 0x7E ? c + 0xFEE0 : c;
    }

    // 節：始まり・品詞・語の番号（-1 は辞書に無い語）・合計コスト・前の節
    final begins = <int>[0], poses = <int>[0], entries = <int>[-1];
    final totals = <int>[0], backs = <int>[-1];
    final endingAt = List<List<int>?>.filled(n + 1, null);
    endingAt[0] = [0];

    void add(int start, int end, int pos, int cost, int entry) {
      var best = _far, back = -1;
      for (final p in endingAt[start]!) {
        final c = totals[p] + _matrix[_rowOf[poses[p]] * _size + pos];
        if (c < best) {
          best = c;
          back = p;
        }
      }
      (endingAt[end] ??= []).add(begins.length);
      begins.add(start);
      poses.add(pos);
      entries.add(entry);
      totals.add(best + cost);
      backs.add(back);
    }

    for (var i = 0; i < n; i++) {
      if (endingAt[i] == null) continue;
      final before = begins.length;
      var found = false;
      final range = _first[chars[i]];
      if (range != null) {
        var (lo, hi) = range;
        for (var depth = 1; lo < hi; depth++) {
          // この長さちょうどの語は、範囲の先頭にある
          if (_wordStart[lo + 1] - _wordStart[lo] == depth) {
            found = true;
            for (var e = _entryStart[lo]; e < _entryStart[lo + 1]; e++) {
              add(i, i + depth, _pos[e], _cost[e], e);
            }
            lo++;
          }
          if (i + depth >= n) break;
          final c = chars[i + depth];
          lo = _bound(lo, hi, depth, c);
          hi = _bound(lo, hi, depth, c + 1);
        }
      }
      final category = _category(chars[i]);
      final (always, group, length) = _unknownRule[category];
      if (found && !always) continue;
      var run = 1;
      while (i + run < n && _sameRun(category, chars[i + run])) {
        run++;
      }
      void addUnknown(int length) {
        for (final (pos, cost) in _unknown[category]) {
          add(i, i + length, pos, cost, -1);
        }
      }

      if (group && run <= 24) addUnknown(run);
      for (var k = 1; k <= length && k <= run; k++) {
        if (!(group && k == run)) addUnknown(k);
      }
      // どこへも進めないときは 1 文字だけ進む（長すぎる記号の並びなど）
      if (begins.length == before) addUnknown(1);
    }

    // 文末（品詞 0）へのつながりまで入れて、いちばん安い並びを選ぶ
    var node = -1, best = _far;
    for (final p in endingAt[n]!) {
      final c = totals[p] + _matrix[_rowOf[poses[p]] * _size];
      if (c < best) {
        best = c;
        node = p;
      }
    }
    final path = <Morpheme>[];
    var end = to;
    while (node > 0) {
      final start = from + begins[node];
      path.add(Morpheme(text.substring(start, end), start, poses[node],
          entries[node] < 0 ? null : _reading(entries[node])));
      end = start;
      node = backs[node];
    }
    out.addAll(path.reversed);
  }

  /// [lo, hi) のうち、[depth] 文字目が [c] 以上になる最初の語。
  int _bound(int lo, int hi, int depth, int c) {
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_chars[_wordStart[mid] + depth] < c) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  String _reading(int entry) {
    final out = StringBuffer();
    for (var i = _readingStart[entry]; i < _readingStart[entry + 1]; i++) {
      final b = _readings[i];
      out.write(switch (b) {
        1 => '/',
        2 => '*',
        3 => 'ー',
        _ => String.fromCharCode(b - 4 + 0x3041),
      });
    }
    return out.toString();
  }

  // 文字の種類（unk.def・char.def の並び）
  static const _default = 0, _kanji = 2, _symbol = 3, _numeric = 4;
  static const _alpha = 5, _hiragana = 6, _katakana = 7, _kanjiNumeric = 8;
  static const _greek = 9, _cyrillic = 10;

  /// 辞書に語があっても候補に入れるか・同じ種類をまとめるか・短く切る長さ
  static const _unknownRule = [
    (false, true, 0), (false, true, 0), (false, false, 2), //
    (true, true, 0), (true, true, 0), (true, true, 0), (false, true, 2),
    (true, true, 2), (true, true, 0), (true, true, 0), (true, true, 0),
  ];

  static const _kanjiNumbers = '一二三四五六七八九十百千万億兆';

  static int _category(int c) {
    if (c >= 0xFF10 && c <= 0xFF19) return _numeric;
    if ((c >= 0xFF21 && c <= 0xFF3A) || (c >= 0xFF41 && c <= 0xFF5A)) {
      return _alpha;
    }
    if (c >= 0x3041 && c <= 0x309F) return _hiragana;
    if ((c >= 0x30A1 && c <= 0x30FF) || (c >= 0xFF66 && c <= 0xFF9F)) {
      return _katakana;
    }
    if (isKanji(c) || c == 0x3007) {
      return _kanjiNumbers.contains(String.fromCharCode(c))
          ? _kanjiNumeric
          : _kanji;
    }
    if (c >= 0xC0 && c <= 0x236) return _alpha;
    if (c >= 0x374 && c <= 0x3FB) return _greek;
    if (c >= 0x400 && c <= 0x50F) return _cyrillic;
    if ((c >= 0xFF01 && c <= 0xFF5E) ||
        (c >= 0x2000 && c <= 0x206F) ||
        (c >= 0x3001 && c <= 0x303F)) {
      return _symbol;
    }
    return _default;
  }

  static bool _sameRun(int category, int c) {
    final other = _category(c);
    return other == category || (category == _kanji && other == _kanjiNumeric);
  }
}

/// 文を分けた 1 語。
class Morpheme {
  const Morpheme(this.surface, this.start, this.pos, this.reading);
  final String surface;

  /// 元の文での始まり
  final int start;
  int get end => start + surface.length;

  /// IPADIC の品詞番号（left-id.def）
  final int pos;

  /// 漢字の部分ごとの読みを `/` で区切ったもの。`*` で始まれば語全体の読み。
  /// 漢字が無ければ空、辞書に無い語は null。
  final String? reading;

  @override
  String toString() => '$surface($reading)';
}
