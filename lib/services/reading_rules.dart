import '../utils/furigana.dart';
import 'reading_analyzer.dart';

/// 辞書だけでは決まらない読みを、前後の語から決め直す。
///
/// 規則は、読みを人が確かめた文（Tatoeba）で実際に多かった間違いから作った。
List<Morpheme> applyReadingRules(List<Morpheme> words) {
  final result = <Morpheme>[];
  for (var i = 0; i < words.length;) {
    final number = _numberAt(words, i);
    if (number != null) {
      result.addAll(number.$2);
      i = number.$1;
      continue;
    }
    final reading = _readingFor(words, i);
    final w = words[i];
    result.add(reading == null
        ? w
        : Morpheme(w.surface, w.start, w.pos, reading));
    i++;
  }
  return result;
}

const _kanjiDigits = '〇一二三四五六七八九';

/// 数字（算用数字・漢数字）だけの語か。
bool _isNumber(String s) => s.split('').every((c) =>
    _digit(c) != null || '十百千万億'.contains(c));

int? _digit(String c) {
  final code = c.codeUnitAt(0);
  if (code >= 0x30 && code <= 0x39) return code - 0x30;
  if (code >= 0xFF10 && code <= 0xFF19) return code - 0xFF10;
  final i = _kanjiDigits.indexOf(c);
  return i < 0 ? null : i;
}

/// 日付や人数に出る大きさ（99 まで）の数。それより大きい数や「千」は null。
int? _value(String s) {
  var total = 0, current = 0;
  for (final c in s.split('')) {
    final d = _digit(c);
    if (d != null) {
      current = current * 10 + d;
    } else if (c == '十') {
      total += (current == 0 ? 1 : current) * 10;
      current = 0;
    } else {
      return null;
    }
  }
  return total + current;
}

const _days = {
  2: 'ふつか', 3: 'みっか', 4: 'よっか', 5: 'いつか', 6: 'むいか', //
  7: 'なのか', 8: 'ようか', 9: 'ここのか', 10: 'とおか',
  14: 'じゅうよっか', 20: 'はつか', 24: 'にじゅうよっか',
};

/// 数え方の言葉：ふつう・「ん」の後（3、何）・つまる音の後（1、6、8、10）
const _counters = {
  '分': ('ふん', 'ぷん', 'ぷん'),
  '本': ('ほん', 'ぼん', 'ぽん'),
  '杯': ('はい', 'ばい', 'ぱい'),
  '匹': ('ひき', 'びき', 'ぴき'),
  '泊': ('はく', 'ぱく', 'ぱく'),
  '発': ('はつ', 'ぱつ', 'ぱつ'),
  '階': ('かい', 'がい', 'かい'),
  '足': ('そく', 'ぞく', 'そく'),
  '軒': ('けん', 'げん', 'けん'),
  '人': ('にん', 'にん', 'にん'),
  '日': ('にち', 'にち', 'にち'),
  '月': ('がつ', 'がつ', 'がつ'),
  '時': ('じ', 'じ', 'じ'),
  '年': ('ねん', 'ねん', 'ねん'),
  '回': ('かい', 'かい', 'かい'),
  '個': ('こ', 'こ', 'こ'),
  '歳': ('さい', 'さい', 'さい'),
  '才': ('さい', 'さい', 'さい'),
  '冊': ('さつ', 'さつ', 'さつ'),
  '点': ('てん', 'てん', 'てん'),
  '着': ('ちゃく', 'ちゃく', 'ちゃく'),
  '頭': ('とう', 'とう', 'とう'),
  '曲': ('きょく', 'きょく', 'きょく'),
  '食': ('しょく', 'しょく', 'しょく'),
  '品': ('ひん', 'ぴん', 'ぴん'),
  '件': ('けん', 'けん', 'けん'),
  '枚': ('まい', 'まい', 'まい'),
  '番': ('ばん', 'ばん', 'ばん'),
  '名': ('めい', 'めい', 'めい'),
  '度': ('ど', 'ど', 'ど'),
  '円': ('えん', 'えん', 'えん'),
  '秒': ('びょう', 'びょう', 'びょう'),
  '台': ('だい', 'だい', 'だい'),
  '位': ('い', 'い', 'い'),
  '週': ('しゅう', 'しゅう', 'しゅう'),
};

/// 1、8、10 の後で音がつまる数え方（一回＝いっかい）。6 は か行・は行だけ。
const _doubling = '分本杯匹泊発階足軒回個歳才冊点着頭曲食品件週';
const _doublingSix = '分本杯匹泊発階軒回個曲品件';

(int, List<Morpheme>)? _numberAt(List<Morpheme> words, int from) {
  var to = from;
  final digits = StringBuffer();
  while (to < words.length &&
      _isNumber(words[to].surface) &&
      (to == from || words[to].start == words[to - 1].end)) {
    digits.write(words[to].surface);
    to++;
  }
  if (to == from || to == words.length) return null;
  final start = words[from].start;
  final number = digits.toString();
  final next = words[to];
  if (next.start != words[to - 1].end || next.reading == null) return null;
  final unit = next.surface[0];
  final counter = _counters[unit];
  // 「3日」「3日間」「30分前」のように、数え方の言葉で始まる短い語だけ
  if (counter == null || !_afterUnit.contains(next.surface.substring(1))) {
    return null;
  }

  Morpheme mark(String surface, int start, String reading) =>
      Morpheme(surface, start, next.pos, reading);
  final tail = <Morpheme>[
    if (next.surface.length > 1)
      mark(next.surface.substring(1), next.start + 1,
          _tailReadings[next.surface[1]] ?? ''),
  ];
  final value = _value(number);
  final after = tail.isNotEmpty
      ? tail.first.surface
      : to + 1 < words.length
          ? words[to + 1].surface
          : '';

  String? whole;
  if (unit == '人' && !after.startsWith('前')) {
    whole = switch (value) { 1 => 'ひとり', 2 => 'ふたり', _ => null };
  } else if (unit == '日') {
    final afterMonth = from > 0 && words[from - 1].surface.endsWith('月');
    whole = value == 1 && afterMonth ? 'ついたち' : _days[value];
  }
  if (whole != null) {
    return (to + 1, [mark('$number$unit', start, '*$whole'), ...tail]);
  }

  final last = number[number.length - 1];
  final lastDigit = last == '十' ? 0 : _digit(last) ?? 0;
  final stops = '1680'.contains('$lastDigit');
  final reading = unit == '分' && lastDigit == 4
      ? 'ぷん'
      // 「3分の1」「四分の一」
      : unit == '分' && after == 'の' && _fraction(words, to + 2)
          ? 'ぶん'
          : lastDigit == 3
              ? counter.$2
              : stops
                  ? counter.$3
                  : counter.$1;
  return (
    to + 1,
    [
      for (var i = from; i < to; i++)
        i == to - 1
            ? mark(words[i].surface, words[i].start,
                _numberReading(words[i].surface, unit))
            : words[i],
      mark(unit, next.start, reading),
      ...tail,
    ]
  );
}

bool _fraction(List<Morpheme> words, int i) =>
    i < words.length && _isNumber(words[i].surface);

const _afterUnit = {'', '間', '目', '前', '後', '半'};
const _tailReadings = {
  '間': 'かん', '目': 'め', '前': 'まえ', '後': 'ご', '半': 'はん', //
};

/// 漢数字の読み。算用数字には付けない。
String _numberReading(String s, String unit) {
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final end = i == s.length - 1;
    final doubled = end && _doubling.contains(unit);
    final next = end ? '' : s[i + 1];
    final reading = switch (s[i]) {
      '〇' => 'れい',
      '一' => doubled || next == '千' ? 'いっ' : 'いち',
      '二' => 'に',
      '三' => 'さん',
      '四' => end && '時人年円'.contains(unit)
          ? 'よ'
          : end && unit == '月'
              ? 'し'
              : 'よん',
      '五' => 'ご',
      '六' => end && _doublingSix.contains(unit) || next == '百' ? 'ろっ' : 'ろく',
      '七' => end && '時月'.contains(unit) ? 'しち' : 'なな',
      '八' => doubled || next == '百' || next == '千' ? 'はっ' : 'はち',
      '九' => end && '時月'.contains(unit) ? 'く' : 'きゅう',
      '十' => doubled ? 'じゅっ' : 'じゅう',
      '百' => i > 0 && s[i - 1] == '三'
          ? 'びゃく'
          : i > 0 && '六八'.contains(s[i - 1])
              ? 'ぴゃく'
              : 'ひゃく',
      '千' => i > 0 && s[i - 1] == '三' ? 'ぜん' : 'せん',
      '万' => 'まん',
      '億' => 'おく',
      _ => '',
    };
    out.write(reading);
  }
  return out.toString();
}

// 前後の語で読みが変わる漢字 --------------------------------------------------

/// 名詞のうち、時や数を表すもの・副詞（IPADIC の品詞番号）
bool _isAdverbial(Morpheme w) =>
    w.pos == 1314 || w.pos == 1305 || w.pos == 1313 || w.pos == 1300 ||
    (w.pos >= 1281 && w.pos <= 1282);

final _whatNan = RegExp(r'^(で|だ|て|と|の|なの|なん|です|時|回|年|月|日|人|個|本|'
    r'度|歳|才|分|曜|枚|冊|階|番|か月|ヶ月|カ月|週|種|杯|匹|点|円|曲|問|皿|頭|通|話|段|名|件|台|軒|袋|便|ページ|'
    r'キロ|センチ|グラム|パーセント|十|百|千|万)');
final _precipitation = RegExp(r'[雨雪霜雹霰霧]|みぞれ|あられ|ひょう|夕立|台風');
final _stomach = RegExp(r'(お腹|おなか|腹|小腹)[がはもの]?(とても|すごく|ちょっと|少し)?$');
/// 「あく」ではなく「ひらく」もの
final _spreads = RegExp(r'花|桜|会|ファイル|アプリ|ページ|サイト|画面|本');
final _school = RegExp(r'(学校|大学|高校|中学|塾|病院|ジム|教室|会社|医院|クリニック|'
    r'スクール|保育園|幼稚園|接骨院|整骨院|歯医者|道場|道|店|施設)'
    r'(に|へ|にも|には|まで)(\S{0,4})$');
final _food = RegExp(r'カレー|ラーメン|料理|味|唐辛子|スパイ|キムチ|麻婆|ソース|食べ|'
    r'舌|口|汁|鍋|わさび|ワサビ|カラシ|激|甘|麺|チゲ');

String? _readingFor(List<Morpheme> words, int i) {
  final w = words[i];
  final prev = i > 0 && words[i - 1].end == w.start ? words[i - 1] : null;
  final next = i + 1 < words.length && words[i + 1].start == w.end
      ? words[i + 1]
      : null;
  final before = prev?.surface ?? '';
  final after = next?.surface ?? '';
  // 同じ文の、少し前までの文字
  String back(int length) {
    final out = StringBuffer();
    var from = i;
    while (from > 0 &&
        words[from - 1].end == words[from].start &&
        !'。！？!?'.contains(words[from - 1].surface) &&
        words[i].start - words[from - 1].start <= length) {
      from--;
    }
    for (var k = from; k < i; k++) {
      out.write(words[k].surface);
    }
    return out.toString();
  }

  String ahead(int length) {
    final out = StringBuffer();
    for (var k = i + 1; k < words.length && out.length < length; k++) {
      if (words[k - 1].end != words[k].start) break;
      if ('。！？!?'.contains(words[k].surface)) break;
      out.write(words[k].surface);
    }
    return out.toString();
  }

  final old = w.reading;
  if (w.surface.startsWith('甘') && old == 'うま') return 'あま';
  switch (w.surface) {
    case '何':
      return _whatNan.hasMatch(ahead(4)) ? 'なん' : 'なに';
    case '中':
      if (RegExp(r'(一日|１日|1日|一晩|一年|今日|今年|世界|日本|家|町|街|国|部屋|'
              r'体|学校|夏|冬)$')
          .hasMatch(back(4))) {
        return 'じゅう';
      }
      return old == 'うち' ? 'なか' : null;
    case '家':
      if (before == 'ん' && prev!.start > 0) return 'ち';
      if (old == 'か' &&
          (prev == null ||
              _isAdverbial(prev) ||
              RegExp(r'(中|日|人|は|が|、)$').hasMatch(before))) {
        return 'いえ';
      }
      return null;
    case '間':
      if (RegExp(r'^(この|その|あの)$').hasMatch(before)) return 'あいだ';
      if (old != 'ま') return null;
      if (RegExp(r'(いつの|つかの|束の|知らぬ|知らない|という|っという)$')
          .hasMatch(back(6))) {
        return null;
      }
      return RegExp(r'(の|い|た|る)$').hasMatch(before) ? 'あいだ' : null;
    case '後':
      if (before == 'その') return 'あと';
      if (old == 'のち') return 'あと';
      return old == 'ご' && (before == 'を' || prev == null || before == 'の')
          ? 'あと'
          : null;
    case '行っ':
      return before == 'を' && !after.startsWith('たり') ? 'おこな' : 'い';
    case '降り' || '降ろ' || '降っ' || '降る' || '降ら' || '降れ':
      if (_precipitation.hasMatch(back(14))) return 'ふ';
      return null;
    case '空い' || '空く' || '空か' || '空き':
      return _stomach.hasMatch(back(10)) ? 'す' : null;
    case '今':
      return old == 'こん' &&
              !RegExp(r'^(シーズン|大会|世紀|学期|年度|回|期|季|場所|作|夏|秋|冬|春)')
                  .hasMatch(after)
          ? 'いま'
          : null;
    case '笑':
      // 文の終わりの「笑」
      return next == null || !isKanji(after.codeUnitAt(0)) ? 'わらい' : null;
    case '懐い' || '懐か' || '懐き' || '懐く':
      return 'なつ';
    case '雨':
      return 'あめ';
    case '金':
      return old == 'きん' && RegExp(r'^(を|が|も|は|に|、|ない|返|欲|使)').hasMatch(after)
          ? 'かね'
          : null;
    case '観':
      return after == 'に' || after == 'て' ? 'み' : null;
    case '他':
      return 'ほか';
    case '夜':
      return after == '更かし' || after == '更' ? 'よ' : null;
    case '辛い' || '辛く' || '辛かっ' || '辛':
      return _food.hasMatch(back(14) + ahead(6)) ? 'から' : null;
    case '通っ':
      return _school.hasMatch(back(14)) ? 'かよ' : null;
    case '通り':
      return prev != null && prev.pos >= 1283 && prev.pos <= 1288 ? 'どお' : null;
    case '来':
      return RegExp(r'^(させ|られ|ない|なかっ|なく|なけれ|よう)').hasMatch(after)
          ? 'こ'
          : null;
    case '来ら' || '来さ':
      return 'こ';
    case '開け':
      return 'あ';
    case '開い' || '開か' || '開く' || '開き':
      return back(12).contains('を') || _spreads.hasMatch(back(8)) ? 'ひら' : 'あ';
    case '止ん' || '止み' || '止む':
      return _precipitation.hasMatch(back(14)) ? 'や' : null;
    case '止め':
      return RegExp(r'(のを|のは|ことを|酒を|タバコを|煙草を|会社を|仕事を|バイトを)$')
              .hasMatch(back(6))
          ? 'や'
          : null;
    case '方':
      return RegExp(r'^(年配|高齢|どんな|あの)$').hasMatch(before) ||
              RegExp(r'(年配|高齢|年寄り)の$').hasMatch(back(5))
          ? 'かた'
          : null;
    case '描い' || '描く' || '描き' || '描か' || '描こ' || '描け':
      return RegExp(r'絵|イラスト|漫画|マンガ|似顔|落書|ネイル').hasMatch(back(14)) ? 'か' : null;
    case '弾い' || '弾く' || '弾き' || '弾か' || '弾こ' || '弾け':
      return old == 'はじ' ? 'ひ' : null;
    case '下':
      return old == 'か' ? 'した' : null;
    case '上':
      return old == 'じょう' && (prev == null || before == 'の') ? 'うえ' : null;
    case '大勢':
      return 'おおぜい';
    case '奴':
      return 'やつ';
    case '木':
      return old == 'こ' ? 'き' : null;
    case '額':
      return RegExp(r'^(に汗|が熱|を触|をぶつ|にキス)').hasMatch(ahead(4)) ? 'ひたい' : null;
    case '頃':
      return prev != null && !RegExp(r'(の|た|る|い|う|く|な|し)$').hasMatch(before)
          ? 'ごろ'
          : null;
    case '種':
      return RegExp(r'^(この|その|あの)$').hasMatch(before) ? 'しゅ' : null;
    case '角':
      return prev == null || prev.pos < 1283 ? 'かど' : null;
    case '辺':
      return RegExp(r'^(この|その|あの|どの|ここら|そこら)$').hasMatch(before)
          ? 'へん'
          : null;
    case '市場':
      return prev == null || prev.pos < 1283 ? 'いちば' : null;
  }
  return null;
}
