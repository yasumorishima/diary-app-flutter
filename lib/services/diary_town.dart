import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../models/diary_entry.dart';

/// 日記のまち（1年分の日記を立体で見せる画面）の形と座標の計算。
///
/// 画面（描画）から切り離してあるので、ここだけでテストできる。
/// 地面は x（右）と y（手前）、高さは z。月ごとに 7列×6行 の島を 3×4 で並べる。

/// 1日分のブロック
class TownBlock {
  const TownBlock({
    required this.entry,
    required this.x,
    required this.y,
    required this.height,
    required this.dayFraction,
  });

  final DiaryEntry entry;

  /// ブロックの中心（地面の座標）
  final double x;
  final double y;
  final double height;

  /// 1年のどのあたりか（0〜1）。建つ順番に使う
  final double dayFraction;
}

/// 1か月分の島
class TownIsland {
  const TownIsland(this.month, this.x, this.y, this.days);

  final int month;

  /// 島の中心
  final double x;
  final double y;

  /// その月の日のマス（中心）
  final List<Offset> days;
}

class DiaryTown {
  DiaryTown._(this.year, this.islands, this.blocks);

  static const int columns = 3;
  static const int rows = 4;
  static const double islandWidth = 7.6;
  static const double islandDepth = 6.6;
  static const double gap = 2.2;

  /// 前後の間は、月の名前を書くので広め
  static const double rowGap = 3.2;

  /// ブロックの太さの半分（1マス = 1.0）
  static const double blockHalf = 0.41;
  static const double maxHeight = 4.0;

  final int year;
  final List<TownIsland> islands;

  /// 日付の古い順
  final List<TownBlock> blocks;

  static Offset _islandCenter(int month) {
    final col = (month - 1) % columns;
    final row = (month - 1) ~/ columns;
    return Offset(
      (col - (columns - 1) / 2) * (islandWidth + gap),
      (row - (rows - 1) / 2) * (islandDepth + rowGap),
    );
  }

  /// 日付のマスの中心。カレンダーと同じ日曜はじまり
  static Offset cellOf(DateTime date) {
    final c = _islandCenter(date.month);
    final first = DateTime(date.year, date.month, 1).weekday % 7;
    final i = first + date.day - 1;
    return Offset(c.dx + (i % 7) - 3, c.dy + (i ~/ 7) - 2.5);
  }

  /// 文字数からブロックの高さ。ひとことでもちゃんと建ち、長文でも高くなりすぎない
  static double heightFor(int chars) =>
      0.7 + (maxHeight - 0.7) * (1 - math.exp(-chars / 90));

  factory DiaryTown.build(int year, Iterable<DiaryEntry> entries) {
    // 1日1ブロック。同じ日が重なっていたら新しい方を使う
    final byDay = <int, DiaryEntry>{};
    for (final e in entries) {
      if (e.date.year != year) continue;
      final key = e.date.month * 100 + e.date.day;
      final other = byDay[key];
      if (other == null || e.updatedAt.isAfter(other.updatedAt)) byDay[key] = e;
    }
    final keys = byDay.keys.toList()..sort();
    final start = DateTime.utc(year);
    return DiaryTown._(
      year,
      [
        for (var m = 1; m <= 12; m++)
          TownIsland(m, _islandCenter(m).dx, _islandCenter(m).dy, [
            for (var d = 1; d <= DateTime(year, m + 1, 0).day; d++)
              cellOf(DateTime(year, m, d)),
          ]),
      ],
      [
        for (final k in keys)
          () {
            final e = byDay[k]!;
            final cell = cellOf(e.date);
            return TownBlock(
              entry: e,
              x: cell.dx,
              y: cell.dy,
              height: heightFor(e.content.characters),
              dayFraction: DateTime.utc(year, e.date.month, e.date.day)
                      .difference(start)
                      .inDays /
                  366,
            );
          }(),
      ],
    );
  }
}

extension on String {
  /// 絵文字を 2 文字と数えない
  int get characters => runes.length;
}

/// 見る向き。平行投影なので、地面の上のものは向きが同じなら同じ形になる
class TownCamera {
  const TownCamera({
    this.yaw = defaultYaw,
    this.pitch = defaultPitch,
    this.zoom = 1,
    this.pan = Offset.zero,
  });

  static const double defaultYaw = -0.42;
  static const double defaultPitch = 0.98;
  static const double minPitch = 0.35;
  static const double maxPitch = 1.45;
  static const double maxZoom = 5;

  final double yaw;
  final double pitch;
  final double zoom;
  final Offset pan;

  TownCamera copyWith({double? yaw, double? pitch, double? zoom, Offset? pan}) =>
      TownCamera(
        yaw: yaw ?? this.yaw,
        pitch: (pitch ?? this.pitch).clamp(minPitch, maxPitch).toDouble(),
        zoom: (zoom ?? this.zoom).clamp(1.0, maxZoom).toDouble(),
        pan: pan ?? this.pan,
      );

  /// 向きを変える。画面の真ん中に見えている地面を軸にするので、
  /// 大きくして見ている月が、回したとたんに画面の外へ飛ばない
  TownCamera turn(double yawBy, double pitchBy, double width, double height) {
    final next = copyWith(yaw: yaw + yawBy, pitch: pitch + pitchBy);
    // 全体が見えているときは、まちの真ん中を軸にする
    if (zoom == 1) return next;
    final center = TownProjection.centerOf(width, height);
    final g = TownProjection(this, width, height).groundAt(center);
    final moved = TownProjection(next, width, height).project(g.dx, g.dy, 0);
    return next.copyWith(pan: pan + center - moved);
  }
}

/// 柱の、見えている 1 つの面。[light] は光の当たりぐあい（上の面は null）
typedef TownFace = ({Offset a, Offset b, Offset c, Offset d, double? light});

/// カメラと画面の大きさから、地面の座標を画面の座標にする
class TownProjection {
  TownProjection(this.camera, double width, double height)
      : _cos = math.cos(camera.yaw),
        _sin = math.sin(camera.yaw),
        _sinP = math.sin(camera.pitch),
        _cosP = math.cos(camera.pitch),
        scale = math.min(
              width / (2 * _halfWidth(camera.yaw)),
              (height - pinRoom) /
                  (2 * _halfWidth(camera.yaw + math.pi / 2) *
                          math.sin(camera.pitch) +
                      DiaryTown.maxHeight * math.cos(camera.pitch)),
            ) *
            0.96 *
            camera.zoom {
    // 高さの半分だけ下げて、いちばん奥の高いブロックが上にはみ出さないようにする
    origin = centerOf(width, height) +
        camera.pan +
        Offset(0, scale * DiaryTown.maxHeight * _cosP / 2);
  }

  /// えらんだ日の目印（ふきだし）の分、上に空けておく高さ
  static const double pinRoom = 44;

  /// 動かす前の、まちの真ん中が来る所。拡大の中心もここ
  static Offset centerOf(double width, double height) =>
      Offset(width / 2, (height + pinRoom) / 2);

  /// 向きを変えたときの、まちの横幅の半分
  static double _halfWidth(double yaw) {
    const w = DiaryTown.columns * DiaryTown.islandWidth +
        (DiaryTown.columns - 1) * DiaryTown.gap;
    const d = DiaryTown.rows * DiaryTown.islandDepth +
        (DiaryTown.rows - 1) * DiaryTown.rowGap +
        DiaryTown.rowGap;
    return (w * math.cos(yaw).abs() + d * math.sin(yaw).abs()) / 2;
  }

  final TownCamera camera;
  final double _cos, _sin, _sinP, _cosP;
  final double scale;
  late final Offset origin;

  Offset project(double x, double y, double z) => Offset(
        origin.dx + scale * (x * _cos - y * _sin),
        origin.dy + scale * ((x * _sin + y * _cos) * _sinP - z * _cosP),
      );

  /// 画面のその場所に見えている地面の座標（[project] の逆）
  Offset groundAt(Offset at) {
    final sx = (at.dx - origin.dx) / scale;
    final sy = (at.dy - origin.dy) / (scale * _sinP);
    return Offset(sx * _cos + sy * _sin, -sx * _sin + sy * _cos);
  }

  /// 大きいほど手前
  double depth(double x, double y) => x * _sin + y * _cos;

  /// 奥から順に並べた番号。この順に描けば手前が奥を隠す
  List<int> backToFront(List<TownBlock> blocks) {
    final order = List<int>.generate(blocks.length, (i) => i);
    final depths = [for (final b in blocks) depth(b.x, b.y)];
    order.sort((a, b) => depths[a].compareTo(depths[b]));
    return order;
  }

  static const _normals = [(0.0, -1.0), (1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)];

  /// 四角い柱の、こちらから見える面（横の面、最後に上の面）。
  /// 描くのにも、押した所を調べるのにも同じものを使う
  List<TownFace> boxFaces(
      double x, double y, double hx, double hy, double z0, double z1) {
    final corners = [
      (x - hx, y - hy),
      (x + hx, y - hy),
      (x + hx, y + hy),
      (x - hx, y + hy),
    ];
    final top = [for (final (cx, cy) in corners) project(cx, cy, z1)];
    final bottom = [for (final (cx, cy) in corners) project(cx, cy, z0)];
    return [
      for (var i = 0; i < 4; i++)
        if (_normals[i].$1 * _sin + _normals[i].$2 * _cos > 0)
          (
            a: top[i],
            b: top[(i + 1) % 4],
            c: bottom[(i + 1) % 4],
            d: bottom[i],
            // 左手前から光が当たっている
            light: (_normals[i].$1 * _sin + _normals[i].$2 * _cos) * 0.6 -
                (_normals[i].$1 * _cos - _normals[i].$2 * _sin) * 0.8,
          ),
      (a: top[0], b: top[1], c: top[2], d: top[3], light: null),
    ];
  }

  /// 押した所のブロックの番号。見えている面の上なら必ずそのブロックを、
  /// 小さくて押しにくいので、外れても [slop] 以内なら一番近いものを選ぶ
  int? hitTest(List<TownBlock> blocks, Offset point, {double slop = 18}) {
    const half = DiaryTown.blockHalf;
    int? near;
    var nearest = slop;
    for (final i in backToFront(blocks).reversed) {
      final b = blocks[i];
      if (boxFaces(b.x, b.y, half, half, 0, b.height)
          .any((f) => _inside(f, point))) {
        return i;
      }
      final top = project(b.x, b.y, b.height);
      final bottom = project(b.x, b.y, 0);
      final y = point.dy.clamp(top.dy, bottom.dy).toDouble();
      final d = (point - Offset(top.dx, y)).distance;
      if (d < nearest) {
        nearest = d;
        near = i;
      }
    }
    return near;
  }

  static bool _inside(TownFace f, Offset p) {
    final q = [f.a, f.b, f.c, f.d];
    var plus = false, minus = false;
    for (var i = 0; i < 4; i++) {
      final e = q[(i + 1) % 4] - q[i], v = p - q[i];
      final cross = e.dx * v.dy - e.dy * v.dx;
      if (cross > 0) plus = true;
      if (cross < 0) minus = true;
    }
    return !(plus && minus);
  }
}
