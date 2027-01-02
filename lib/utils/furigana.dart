/// アプリの決まった文に付ける、ふりがなの辞書。
///
/// 読みはすべてアプリの中に持つ。外のサービスには何も送らない。
/// 日記の本文の読みは、ここではなく `lib/services/reading_analyzer.dart` が決める。
///
/// 文を足したり直したりして漢字の読みが足りなくなると
/// `test/furigana_test.dart` が落ちる。そのときは [_phrases] に足す。
library;

/// 文の中の [start]〜[end] の漢字に付ける読み。
class Furigana {
  final int start;
  final int end;
  final String reading;
  const Furigana(this.start, this.end, this.reading);
}

/// 書き方は `漢(かん)字(じ)`。まとめて読むものは `{今日}(きょう)`。
/// 送りがなやまわりの語も含めてよく、長いものから先に当てる。
/// 読みが 2 つ以上ある漢字は、まわりの語ごと書いて読みを決める。
const String _phrases = '''
連(れん)用(よう)日(にっ)記(き) 日(にっ)記(き) 毎(まい)日(にち) {今日}(きょう) {今年}(ことし)
今(こん)月(げつ) 今(いま)すぐ 前(まえ)の日(ひ) 次(つぎ)の日(ひ) この日(ひ) 同(おな)じ日(ひ)
書(か)いた日(ひ) 日(ひ)付(づけ) 日(にち)間(かん) 日(にっ)数(すう) 日(にち) 年(ねん)
年(とし)を選(せん)択(たく) 年(とし)と月(つき) 前(まえ)の月(つき) 次(つぎ)の月(つき)
月(つき)ごと 1ヶ(か)月(げつ) 週(しゅう)間(かん) 前(まえ) 次(つぎ) 件(けん) 分(ふん)
記(き)録(ろく) 残(のこ) 書(か) 検(けん)索(さく) 統(とう)計(けい) 設(せっ)定(てい) 未(み)設(せっ)定(てい)
過(か)去(こ) 別(べつ) 表(ひょう)示(じ) 選(せん)択(たく) 選(えら)ぶ 未(み)来(らい) 気(き)分(ぶん)
嬉(うれ) 悲(かな) 怒(いか) 眠(ねむ) 考(かんが) え中(ちゅう) 保(ほ)存(ぞん)中(ちゅう) 検(けん)索(さく)中(ちゅう)
中(なか) 穏(おだ) 楽(たの) 不(ふ)安(あん) 内(ない)容(よう) 入(にゅう)力(りょく) 例(れい)
仕(し)事(ごと) 趣(しゅ)味(み) 家(か)族(ぞく) 区(く)切(ぎ) 複(ふく)数(すう) 保(ほ)存(ぞん)
タグ名(めい) アプリ名(めい) 名(な)前(まえ) 候(こう)補(ほ) 該(がい)当(とう) 見(み) 試(ため)
結(けっ)果(か) 発(はっ)生(せい) 総(そう) 日(にっ)記(き)数(すう) 連(れん)続(ぞく) 平(へい)均(きん)
文(も)字(じ) 文(も)字(じ)数(すう) 率(りつ) 期(き)間(かん) 最(さい)初(しょ) 最(さい)新(しん)
始(はじ) 読(よ)み込(こ) 取(と)り込(こ) 読(よ) 上(あ)げ 失(しっ)敗(ぱい) 常(つね) 明(あか) 暗(くら)
使(し)用(よう) 使(つか) 端(たん)末(まつ) 端(たん)末(まつ)内(ない) 旧(きゅう)端(たん)末(まつ) 新(しん)端(たん)末(まつ)
従(したが) 管(かん)理(り) 機(き)種(しゅ) 変(へん)更(こう) 復(ふく)元(げん) 全(ぜん)データ 全(すべ)て
削(さく)除(じょ) 取(と) 消(け) 移(い)行(こう) 移(い)動(どう) 移(うつ) 事(じ)前(ぜん) 転(てん)送(そう) 等(とう)
完(かん)了(りょう) 情(じょう)報(ほう) 有(ゆう)効(こう) 操(そう)作(さ) 本(ほん)当(とう) 続(つづ)
思(おも) 思(おも)い出(で) 出(だ)せ 編(へん)集(しゅう) 一(いち)度(ど) 言(げん)語(ご) 合(ごう)計(けい)
新(しん)規(き) 重(ちょう)複(ふく) 既(き)存(そん) 上(うわ)書(が) 利(り)用(よう)規(き)約(やく) 開(ひら) 戻(もど)
決(き) 時(じ)刻(こく) 通(つう)知(ち) 出(で)来(き)事(ごと) 許(きょ)可(か) 起(き)動(どう)時(じ)
生(せい)体(たい)認(にん)証(しょう) 認(にん)証(しょう) 画(が)面(めん) 保(ほ)護(ご) 解(かい)除(じょ)
最(さい)終(しゅう) 履(り)歴(れき) 最(さい)後(ご) 以(い)上(じょう) 以(い)降(こう) 経(けい)過(か) 経(た)ち 守(まも)
動(うご) 言(こと)葉(ば) 言(い) 自(じ)動(どう) 分(ぶん)析(せき) 送(そう)信(しん) 振(ふ) 返(かえ)
最(さい)長(ちょう) 画(が)像(ぞう) 意(い)味(み) 気(き) 理(り)由(ゆう) 密(みつ)度(ど)
筆(ひっ)記(き)開(かい)示(じ) 心(こころ) 引(ひ) 同(おな) 同(どう)時(じ)長(なが)押(お) 押(お)
研(けん)究(きゅう) 方(かた) 良(よ) 心(しん)理(り)学(がく) 基(もと) 効(こう)果(か) 報(ほう)告(こく)
実(じっ)践(せん) 機(き)能(のう) 治(ち)療(りょう) 保(ほ)証(しょう) 新(あたら)しい 新(あたら)しく 向(む)
人(にん)間(げん)関(かん)係(けい) 手(て) 止(と) 終(お) 終(しゅう)了(りょう) 早(はや) 推(すい)奨(しょう)
本(ほん)体(たい) 本(ほん)文(ぶん) 任(にん)意(い) 記(き)入(にゅう)済(ず) 少(すく) 題(だい) 集(あつ)
笑(わら) 食(た) 応(おう)援(えん) 会(あ) 人(ひと) 最(さい)近(きん) 小(ちい) 一(ひと)言(こと) 一(いっ)歩(ぽ)
達(たっ)成(せい) 自(じ)分(ぶん) 開(かい)発(はつ)者(しゃ) 前(ぜん)回(かい) 追(つい)加(か) 更(こう)新(しん)
Drive上(じょう) 継(つ) 下(した) 破(は)棄(き) 学(がく)習(しゅう) 補(ほ)助(じょ) 音(おん)量(りょう) 大(だい)小(しょう)
切(き)り替(か) 要(よう)素(そ) 点(てん) 一(いち)覧(らん) 閉(と) 2本(ほん)指(ゆび) 指(ゆび) 200本(ぽん)
間(かん) 内(ない) 合(あ)う
書(か)いた日(にっ)記(き) 前(まえ)の日(にっ)記(き) 次(つぎ)の日(にっ)記(き) この日(にっ)記(き)
回(まわ)す 回(かい) 大(おお) 元(もと) 漢(かん)字(じ) 日(に)本(ほん)語(ご)
''';

/// 漢字か（ふりがなが要る文字か）。
bool isKanji(int codeUnit) =>
    (codeUnit >= 0x4E00 && codeUnit <= 0x9FFF) ||
    (codeUnit >= 0x3400 && codeUnit <= 0x4DBF) ||
    codeUnit == 0x3005; // 々

final RegExp _mark = RegExp(r'(?:\{([^}]+)\}|(.))\(([ぁ-んー]+)\)');

class _Entry {
  final String text;
  final List<Furigana> marks;
  const _Entry(this.text, this.marks);
}

_Entry _parse(String source) {
  final text = StringBuffer();
  final marks = <Furigana>[];
  var from = 0;
  for (final m in _mark.allMatches(source)) {
    text.write(source.substring(from, m.start));
    final base = (m[1] ?? m[2])!;
    marks.add(Furigana(text.length, text.length + base.length, m[3]!));
    text.write(base);
    from = m.end;
  }
  text.write(source.substring(from));
  return _Entry(text.toString(), marks);
}

/// 先頭の文字 → その文字で始まる語（長い順）。
final Map<String, List<_Entry>> _index = () {
  final map = <String, List<_Entry>>{};
  for (final p in _phrases.split(RegExp(r'\s+'))) {
    if (p.isEmpty) continue;
    final e = _parse(p);
    map.putIfAbsent(e.text[0], () => []).add(e);
  }
  for (final list in map.values) {
    list.sort((a, b) => b.text.length.compareTo(a.text.length));
  }
  return map;
}();

/// 数字と「日」で読みが変わるもの（3日＝みっか）。
const Map<int, String> _dayReadings = {
  2: 'ふつか',
  3: 'みっか',
  4: 'よっか',
  5: 'いつか',
  6: 'むいか',
  7: 'なのか',
  8: 'ようか',
  9: 'ここのか',
  10: 'とおか',
  14: 'じゅうよっか',
  20: 'はつか',
  24: 'にじゅうよっか',
};

final RegExp _day = RegExp(r'(\d+)日');
final RegExp _month = RegExp(r'(\d+)月');
final RegExp _weekday = RegExp(r'[(（]([月火水木金土日])[)）]');
final RegExp _digit = RegExp(r'\d');

const Map<String, String> _weekdayReadings = {
  '月': 'げつ',
  '火': 'か',
  '水': 'すい',
  '木': 'もく',
  '金': 'きん',
  '土': 'ど',
  '日': 'にち',
};

/// 日付・曜日のように、数字やかっこで読みが決まるもの。
(int, List<Furigana>)? _matchDate(String text, int i) {
  // カレンダーの見出しのように、曜日 1 文字だけの文
  if (text.length == 1 && _weekdayReadings[text] != null) {
    return (1, [Furigana(0, 1, _weekdayReadings[text]!)]);
  }
  final w = _weekday.matchAsPrefix(text, i);
  if (w != null) {
    return (w.end, [Furigana(i + 1, i + 2, _weekdayReadings[w[1]]!)]);
  }
  // 「12」の「2」から読み始めない
  if (i > 0 && _digit.hasMatch(text[i - 1])) return null;
  final m = _month.matchAsPrefix(text, i);
  if (m != null) return (m.end, [Furigana(m.end - 1, m.end, 'がつ')]);
  final d = _day.matchAsPrefix(text, i);
  if (d != null) {
    final n = int.tryParse(d[1]!);
    // 「1月1日」はついたち、「1日つづいてる」はいちにち
    final reading = n == 1 && i > 0 && text[i - 1] == '月'
        ? 'ついたち'
        : _dayReadings[n];
    return (
      d.end,
      [
        if (reading != null)
          Furigana(i, d.end, reading)
        else
          Furigana(d.end - 1, d.end, 'にち'),
      ]
    );
  }
  return null;
}

/// [text] の漢字に付ける読みを、前から順に返す。
/// 辞書に無い漢字には何も付けない（まちがった読みを出すより良い）。
List<Furigana> furiganaFor(String text) {
  final result = <Furigana>[];
  var i = 0;
  while (i < text.length) {
    final date = _matchDate(text, i);
    if (date != null) {
      result.addAll(date.$2);
      i = date.$1;
      continue;
    }
    _Entry? hit;
    for (final e in _index[text[i]] ?? const <_Entry>[]) {
      if (text.startsWith(e.text, i)) {
        hit = e;
        break;
      }
    }
    if (hit == null) {
      i++;
      continue;
    }
    for (final m in hit.marks) {
      result.add(Furigana(i + m.start, i + m.end, m.reading));
    }
    i += hit.text.length;
  }
  return result;
}

/// 読みを `漢(かん)字(じ)` の形で書き出す（確かめる用）。
String annotate(String text) {
  final out = StringBuffer();
  var from = 0;
  for (final f in furiganaFor(text)) {
    out.write(text.substring(from, f.start));
    final base = text.substring(f.start, f.end);
    out.write('${base.length > 1 ? '{$base}' : base}(${f.reading})');
    from = f.end;
  }
  out.write(text.substring(from));
  return out.toString();
}
