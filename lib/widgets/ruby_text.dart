import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/furigana_provider.dart';
import '../utils/furigana.dart';

/// ふりがなを出す設定で、日本語の画面か。
bool furiganaOn(BuildContext context) =>
    (context.watch<FuriganaProvider?>()?.enabled ?? false) &&
    Localizations.localeOf(context).languageCode == 'ja';

/// 入力欄の薄い案内文。ふりがなを出すときだけ [hint] が入り、
/// 出さないときは今までどおり [hintText] に入る。
({String? hintText, Widget? hint}) rubyHint(
        BuildContext context, String text, TextStyle style) =>
    furiganaOn(context)
        ? (hintText: null, hint: RubyText(text, style: style))
        : (hintText: text, hint: null);

/// アプリの決まった文を出す [Text]。設定で「ふりがな」を入れると、
/// 日本語の画面のときだけ漢字の上に読みを描く。
///
/// ふりがなは絵として重ねるだけで、文字そのものは変えない。だから
/// 折り返しと読み上げは今までどおりで、読み上げが二重に読むこともない。
///
/// 日記の本文など、使う人が書いた文には [RubyText.diary] を使う。
class RubyText extends StatelessWidget {
  const RubyText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.semanticsLabel,
  }) : _diary = false;

  /// 使う人が書いた文。読みは辞書で自動で決める（[FuriganaProvider.diaryMarks]）。
  ///
  /// 辞書を読み込んだときや、漢字の無い日記に移ったときに高さが変わらないよう、
  /// 漢字が無くても行の高さは同じにする。
  const RubyText.diary(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.semanticsLabel,
  }) : _diary = true;

  final bool _diary;
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final String? semanticsLabel;

  Text _text(TextStyle? style) => Text(
        data,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        semanticsLabel: semanticsLabel,
      );

  @override
  Widget build(BuildContext context) {
    if (!furiganaOn(context)) return _text(style);
    final marks = _diary
        ? context.watch<FuriganaProvider>().diaryMarks(data) ?? const []
        : furiganaFor(data);
    if (marks.isEmpty && !_diary) return _text(style);

    final base = DefaultTextStyle.of(context).style.merge(style);
    final size = MediaQuery.textScalerOf(context).scale(base.fontSize ?? 14);
    // 本文の半分。小さい字でもつぶれないように下限を置く
    final rubySize = math.max(size * 0.5, 7.0);
    // 漢字の高さ（約 0.92 字分）＋ふりがな＋すき間が 1 行に入る行の高さ
    final needed = 0.92 + rubySize * 1.05 / size + 0.22;
    final height = math.max(base.height ?? 0, needed);
    // 1 行目の上には前の行のすき間が無いので、足りない分だけ空ける
    final top = math.max(
        0.0, size * (0.46 + 0.02) + rubySize * 1.05 - size * height / 2);

    return _RubyPaint(
      marks: marks,
      baseSize: size,
      style: TextStyle(
        inherit: false,
        color: base.color,
        fontFamily: base.fontFamily,
        fontFamilyFallback: base.fontFamilyFallback,
        fontSize: rubySize,
        fontWeight: FontWeight.w600,
        height: 1,
        locale: const Locale('ja'),
        textBaseline: TextBaseline.alphabetic,
      ),
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: _text((style ?? const TextStyle()).copyWith(
          height: height,
          leadingDistribution: TextLeadingDistribution.even,
        )),
      ),
    );
  }
}

class _RubyPaint extends SingleChildRenderObjectWidget {
  const _RubyPaint({
    required this.marks,
    required this.baseSize,
    required this.style,
    required super.child,
  });

  final List<Furigana> marks;
  final double baseSize;
  final TextStyle style;

  @override
  RenderRuby createRenderObject(BuildContext context) =>
      RenderRuby(marks, baseSize, style);

  @override
  void updateRenderObject(BuildContext context, RenderRuby renderObject) {
    renderObject.update(marks, baseSize, style);
  }
}

/// 置き場所の決まったふりがな 1 つ。
class PlacedRuby {
  PlacedRuby(this.reading, this.base, this.painter);
  final String reading;

  /// 下の漢字の範囲
  final Rect base;
  final TextPainter painter;
  double left = 0;
  double scale = 1;
  double top = 0;

  Rect get rect =>
      Rect.fromLTWH(left, top, painter.width * scale, painter.height);
}

/// 子の文字の並びを見て、漢字の上にふりがなを描く。
class RenderRuby extends RenderProxyBox {
  RenderRuby(this._marks, this._baseSize, this._style);

  List<Furigana> _marks;
  double _baseSize;
  TextStyle _style;
  List<PlacedRuby>? _placed;

  void update(List<Furigana> marks, double baseSize, TextStyle style) {
    if (listEquals(marks, _marks) && baseSize == _baseSize && style == _style) {
      return;
    }
    _marks = marks;
    _baseSize = baseSize;
    _style = style;
    _clear();
    markNeedsPaint();
  }

  void _clear() {
    for (final p in _placed ?? const <PlacedRuby>[]) {
      p.painter.dispose();
    }
    _placed = null;
  }

  @override
  void performLayout() {
    super.performLayout();
    _clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  RenderParagraph? _paragraph() {
    RenderParagraph? found;
    void visit(RenderObject o) {
      if (found != null) return;
      if (o is RenderParagraph) {
        found = o;
      } else {
        o.visitChildren(visit);
      }
    }

    visitChildren(visit);
    return found;
  }

  /// いまの並びでの、ふりがなの置き場所。
  List<PlacedRuby> get placed => _placed ??= _place();

  List<PlacedRuby> _place() {
    final paragraph = _paragraph();
    if (paragraph == null) return [];
    final origin =
        MatrixUtils.transformPoint(paragraph.getTransformTo(this), Offset.zero);
    final result = <PlacedRuby>[];
    var run = <PlacedRuby>[];
    int? runEnd;

    void closeRun() {
      _spread(run);
      result.addAll(run);
      run = [];
    }

    for (final m in _marks) {
      final boxes = paragraph
          .getBoxesForSelection(
              TextSelection(baseOffset: m.start, extentOffset: m.end))
          .map((b) => b.toRect())
          // 「…」で省かれた所には付けない
          .where((r) =>
              r.width > 0 &&
              r.right <= paragraph.size.width + 1 &&
              r.bottom <= paragraph.size.height + 1)
          .toList();
      if (boxes.isEmpty) continue;
      // 同じ行の箱は 1 つにまとめ、行をまたいだら読みを幅の割合で分ける
      final lines = <Rect>[];
      for (final b in boxes) {
        if (lines.isNotEmpty && (lines.last.center.dy - b.center.dy).abs() < 2) {
          lines.last = lines.last.expandToInclude(b);
        } else {
          lines.add(b);
        }
      }
      final total = lines.fold(0.0, (sum, r) => sum + r.width);
      var used = 0;
      for (var i = 0; i < lines.length; i++) {
        final rect = lines[i].shift(origin);
        final end = i == lines.length - 1
            ? m.reading.length
            : math.min(m.reading.length,
                used + (m.reading.length * rect.width / total).round());
        final reading = m.reading.substring(used, end);
        used = end;
        if (reading.isEmpty) continue;
        final p = PlacedRuby(
          reading,
          rect,
          TextPainter(
            text: TextSpan(text: reading, style: _style),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout(),
        );
        // 漢字は行の箱のほぼ真ん中にある。その上端のすぐ上に置く
        p.top = rect.center.dy - _baseSize * 0.48 - p.painter.height;
        if (run.isNotEmpty &&
            (m.start != runEnd ||
                (run.last.base.center.dy - rect.center.dy).abs() > 2)) {
          closeRun();
        }
        run.add(p);
      }
      runEnd = m.end;
    }
    closeRun();
    return result;
  }

  /// 続いた漢字のふりがなを、重ならないように並べる。
  /// となりのかなの上へは 1/4 字分まではみ出してよい。入らなければ横に縮める。
  void _spread(List<PlacedRuby> run) {
    if (run.isEmpty) return;
    final minX = run.first.base.left - _baseSize * 0.25;
    final maxX = run.last.base.right + _baseSize * 0.25;
    final total = run.fold(0.0, (sum, p) => sum + p.painter.width);
    final scale = math.min(1.0, (maxX - minX) / total);
    var x = minX;
    for (final p in run) {
      p.scale = scale;
      final w = p.painter.width * scale;
      p.left = math.max(x, p.base.center.dx - w / 2);
      x = p.left + w;
    }
    x = maxX;
    for (final p in run.reversed) {
      final w = p.painter.width * scale;
      p.left = math.min(p.left, x - w);
      x = p.left;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final canvas = context.canvas;
    for (final p in placed) {
      canvas.save();
      canvas.translate(offset.dx + p.left, offset.dy + p.top);
      canvas.scale(p.scale, 1);
      p.painter.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }
}
