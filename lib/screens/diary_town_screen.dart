import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:diary_app/l10n/app_localizations.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import '../models/diary_entry.dart';
import '../providers/theme_provider.dart';
import '../services/database_service.dart';
import '../services/diary_town.dart';
import '../utils/theme.dart';
import '../widgets/mood_button.dart';
import 'write_screen.dart';
import '../widgets/ruby_text.dart';

/// 日記のまち。1年分の日記が、書いた日ごとのブロックになって建つ。
///
/// 色は気分、高さは書いた量。指で回し、2本の指で大きくする。
/// 点数や評価は出さない（ふりかえり画面と同じ方針）。
class DiaryTownScreen extends StatefulWidget {
  const DiaryTownScreen({super.key});

  @override
  State<DiaryTownScreen> createState() => _DiaryTownScreenState();
}

/// 気分ごとのブロックの色。色だけに頼らないよう、画面では絵文字と並べて出す
Color townMoodColor(String mood) => switch (mood) {
      '😆' => AppTheme.popYellow2,
      '🙂' => AppTheme.popMint,
      '😐' => AppTheme.popSky2,
      '😢' => AppTheme.popGrape,
      '😠' => AppTheme.popPink2,
      _ => const Color(0xFFB9AECB),
    };

/// 開いたときに、少し横からくるっと回って正面に来る
double _introYaw(double t) => -1.2 * (1 - Curves.easeOutCubic.transform(t));

class _DiaryTownScreenState extends State<DiaryTownScreen>
    with SingleTickerProviderStateMixin {
  final _db = DatabaseService();
  final _camera = ValueNotifier(const TownCamera());
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  bool _isLoading = true;
  List<DiaryEntry> _entries = [];
  List<int> _years = [];
  DiaryTown? _town;
  int? _selected;
  TownCamera _gestureStart = const TownCamera();
  Offset _gestureFocal = Offset.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _intro.dispose();
    _camera.dispose();
    super.dispose();
  }

  Future<void> _load({DateTime? keep}) async {
    try {
      final entries = await _db.getAllEntries();
      if (!mounted) return;
      _entries = entries;
      _years = entries.map((e) => e.date.year).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
      if (_years.isEmpty) {
        _town = null;
      } else {
        final want = keep?.year ?? DateTime.now().year;
        _showYear(_years.contains(want) ? want : _years.first,
            animate: keep == null);
        if (keep != null) {
          final i = _town!.blocks
              .indexWhere((b) => DateUtils.isSameDay(b.entry.date, keep));
          if (i >= 0) _selected = i;
        }
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: RubyText(l10n.randomError(e.toString())),
            backgroundColor: AppTheme.dangerFill,
          ),
        );
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  void _showYear(int year, {bool animate = true}) {
    final town = DiaryTown.build(year, _entries);
    _town = town;
    _selected = town.blocks.isEmpty ? null : town.blocks.length - 1;
    if (!animate) return;
    // 端末で「アニメーションを減らす」にしている人には、建った後だけを見せる
    if (MediaQuery.of(context).disableAnimations) {
      _intro.value = 1;
    } else {
      _intro.forward(from: 0);
    }
  }

  void _step(int by) {
    final i = _selected;
    if (i == null) return;
    final next = i + by;
    if (next < 0 || next >= _town!.blocks.length) return;
    setState(() => _selected = next);
  }

  Future<void> _open(DiaryEntry entry) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            WriteScreen(targetDate: entry.date, existingEntry: entry),
      ),
    );
    if (result != true || !mounted) return;
    // 「書く」画面で別の日に移って保存することもあるので、いま保存した日を見せる
    final all = await _db.getAllEntries();
    if (!mounted) return;
    if (all.isEmpty) {
      // 最後の 1 件を消して戻ってきた
      await _load();
      return;
    }
    final saved =
        all.reduce((a, b) => b.updatedAt.isAfter(a.updatedAt) ? b : a);
    await _load(keep: saved.date);
  }

  /// 建っている途中でさわられたら、その向きのまま建て終える。
  /// 見えている形と押した所の判定をずらさないため
  void _finishIntro() {
    if (!_intro.isAnimating) return;
    final cam = _camera.value;
    _camera.value = cam.copyWith(yaw: cam.yaw + _introYaw(_intro.value));
    _intro.value = 1;
  }

  void _onScaleStart(ScaleStartDetails d) {
    _finishIntro();
    _gestureStart = _camera.value;
    _gestureFocal = d.localFocalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails d, Size size) {
    final cam = _camera.value;
    if (d.pointerCount < 2) {
      _camera.value = cam.turn(-d.focalPointDelta.dx * 0.008,
          d.focalPointDelta.dy * 0.006, size.width, size.height);
      return;
    }
    // つまんだ所が指の下に残るように拡大する
    final center = TownProjection.centerOf(size.width, size.height);
    final zoom = (_gestureStart.zoom * d.scale)
        .clamp(1.0, TownCamera.maxZoom)
        .toDouble();
    final ratio = zoom / _gestureStart.zoom;
    final pan = d.localFocalPoint -
        center -
        (_gestureFocal - center - _gestureStart.pan) * ratio;
    // まちを画面の外へ見失わない。元の大きさに戻したら真ん中に戻る
    final limit = size * (zoom / 2 * math.min(1, zoom - 1));
    _camera.value = cam.copyWith(
      zoom: zoom,
      pan: Offset(
        pan.dx.clamp(-limit.width, limit.width).toDouble(),
        pan.dy.clamp(-limit.height, limit.height).toDouble(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final l10n = AppLocalizations.of(context)!;
    final town = _town;

    return Scaffold(
      backgroundColor: isDark ? AppTheme.darkBg : AppTheme.lightBg,
      body: Column(
        children: [
          _buildHeader(isDark, l10n),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : town == null
                    ? _buildEmpty(isDark, l10n)
                    : _buildTown(town, isDark, l10n),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isDark, AppLocalizations l10n) {
    Widget yearText(int y, Color color) => Text(
          '$y',
          style: TextStyle(
              color: color, fontWeight: FontWeight.bold, fontSize: 18),
        );
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        left: 4,
        right: 12,
        bottom: 18,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppTheme.dimForDark(
              AppTheme.townGradient, isDark),
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back, color: AppTheme.headerText(isDark)),
            tooltip: l10n.a11yBack,
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: RubyText(
              '🏙️ ${l10n.diaryTown}',
              semanticsLabel: l10n.diaryTown,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: AppTheme.headerText(isDark),
              ),
            ),
          ),
          if (_years.length > 1)
            DropdownButton<int>(
              value: _town?.year,
              underline: const SizedBox.shrink(),
              iconEnabledColor: AppTheme.headerText(isDark),
              dropdownColor: AppTheme.cardColor(isDark),
              selectedItemBuilder: (context) => [
                for (final y in _years)
                  Center(child: yearText(y, AppTheme.headerText(isDark))),
              ],
              items: [
                for (final y in _years)
                  DropdownMenuItem(
                      value: y, child: yearText(y, AppTheme.textColor(isDark))),
              ],
              onChanged: (y) {
                if (y == null || y == _town?.year) return;
                setState(() => _showYear(y));
              },
            ),
        ],
      ),
    );
  }

  Widget _buildEmpty(bool isDark, AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const ExcludeSemantics(
              child: Text('🏗️', style: TextStyle(fontSize: 64))),
          const SizedBox(height: 16),
          RubyText(
            l10n.yearReviewNoData,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textColor(isDark),
            ),
          ),
          const SizedBox(height: 8),
          RubyText(
            l10n.startWritingDiary,
            style: TextStyle(color: AppTheme.subTextColor(isDark)),
          ),
        ],
      ),
    );
  }

  Widget _buildTown(DiaryTown town, bool isDark, AppLocalizations l10n) {
    final months = DateFormat.MMM(Localizations.localeOf(context).toLanguageTag());
    final labels = [
      for (var m = 1; m <= 12; m++) months.format(DateTime(town.year, m)),
    ];
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: _buildCanvas(town, labels, isDark, l10n),
                ),
                Positioned(
                  right: 8,
                  top: 4,
                  child: IconButton(
                    icon: Icon(Icons.restart_alt,
                        color: AppTheme.subTextColor(isDark)),
                    tooltip: l10n.townResetView,
                    onPressed: () => _camera.value = const TownCamera(),
                  ),
                ),
              ],
            ),
          ),
          // 文字を大きくしていても、横向きでも、まちが見える分は残す
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight * 0.5),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                  12, 0, 12, 12 + MediaQuery.of(context).padding.bottom),
              child: Column(
                children: [
                  _buildLegend(town, isDark, l10n),
                  const SizedBox(height: 10),
                  if (_selected != null)
                    _buildEntryCard(town, _selected!, isDark, l10n),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCanvas(DiaryTown town, List<String> labels, bool isDark,
      AppLocalizations l10n) {
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      // 絵は読み上げられないので、何の絵かだけを伝える。
      // 中身は下のカードと「前の日記・次の日記」で全部たどれる
      return Semantics(
        label: l10n.townSummary(town.year, town.blocks.length),
        image: true,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onScaleStart: _onScaleStart,
          onScaleUpdate: (d) => _onScaleUpdate(d, size),
          onTapUp: (d) {
            _finishIntro();
            final hit = TownProjection(_camera.value, size.width, size.height)
                .hitTest(town.blocks, d.localPosition);
            if (hit != null) setState(() => _selected = hit);
          },
          child: RepaintBoundary(
            child: CustomPaint(
              size: size,
              painter: _TownPainter(
                town: town,
                camera: _camera,
                intro: _intro,
                selected: _selected,
                labels: labels,
                isDark: isDark,
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildLegend(DiaryTown town, bool isDark, AppLocalizations l10n) {
    final counts = <String, int>{};
    for (final b in town.blocks) {
      counts[b.entry.mood] = (counts[b.entry.mood] ?? 0) + 1;
    }
    final moods = [
      for (final m in moodOptions(l10n))
        if (counts.containsKey(m.emoji)) m.emoji,
      // 昔の版の気分など、いまの 5 つに無いもの
      ...counts.keys.where(
          (k) => k.isNotEmpty && !moodOptions(l10n).any((m) => m.emoji == k)),
      if (counts.containsKey('')) '',
    ];
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final mood in moods)
              Semantics(
                label:
                    '${mood.isEmpty ? l10n.notSet : moodLabelOf(l10n, mood)} ${counts[mood]}${l10n.times}',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: townMoodColor(mood),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${mood.isEmpty ? '🫥' : mood} ${counts[mood]}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textColor(isDark),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        RubyText(
          l10n.townHint,
          textAlign: TextAlign.center,
          style:
              TextStyle(fontSize: 12, color: AppTheme.subTextColor(isDark)),
        ),
      ],
    );
  }

  Widget _buildEntryCard(
      DiaryTown town, int index, bool isDark, AppLocalizations l10n) {
    final entry = town.blocks[index].entry;
    final date = DateFormat.yMMMEd(
            Localizations.localeOf(context).toLanguageTag())
        .format(entry.date);
    final mood = entry.mood.isEmpty ? '' : moodLabelOf(l10n, entry.mood);
    final arrow = AppTheme.textColor(isDark);
    return Material(
      color: AppTheme.cardColor(isDark),
      borderRadius: BorderRadius.circular(20),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            color: arrow,
            tooltip: l10n.townPrevEntry,
            onPressed: index == 0 ? null : () => _step(-1),
          ),
          Expanded(
            child: Semantics(
              // 前後の日記へ移ったことを読み上げに伝える
              liveRegion: true,
              button: true,
              label: [date, mood, entry.content]
                  .where((s) => s.isNotEmpty)
                  .join(' '),
              onTap: () => _open(entry),
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _open(entry),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Text(entry.mood.isEmpty ? '🫥' : entry.mood,
                          style: const TextStyle(fontSize: 30)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RubyText(
                              date,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.subTextColor(isDark),
                              ),
                            ),
                            const SizedBox(height: 2),
                            // 日記ごとにカードの高さが変わると、まちが上下に動いてしまう
                            RubyText.diary(
                              '${entry.content}\n',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14,
                                  height: 1.4,
                                  color: AppTheme.textColor(isDark)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            color: arrow,
            tooltip: l10n.townNextEntry,
            onPressed:
                index == town.blocks.length - 1 ? null : () => _step(1),
          ),
        ],
      ),
    );
  }
}

/// 四角形をためて 1 回で描く。1年分で 1000 面を超えるので、1 面ずつ描くと重い
class _Mesh {
  final _xy = <double>[];
  final _colors = <int>[];

  void quad(Offset a, Offset b, Offset c, Offset d, Color color) {
    for (final p in [a, b, c, a, c, d]) {
      _xy
        ..add(p.dx)
        ..add(p.dy);
      _colors.add(color.toARGB32());
    }
  }

  void paint(Canvas canvas) {
    if (_xy.isEmpty) return;
    final v = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.fromList(_xy),
      colors: Int32List.fromList(_colors),
    );
    canvas.drawVertices(v, BlendMode.dst, Paint());
    v.dispose();
  }
}

class _TownPainter extends CustomPainter {
  _TownPainter({
    required this.town,
    required this.camera,
    required this.intro,
    required this.selected,
    required this.labels,
    required this.isDark,
  }) : super(repaint: Listenable.merge([camera, intro]));

  final DiaryTown town;
  final ValueNotifier<TownCamera> camera;
  final Animation<double> intro;
  final int? selected;
  final List<String> labels;
  final bool isDark;

  static const _slab = 0.55;

  void _box(_Mesh mesh, TownProjection p, double x, double y, double hx,
      double hy, double z0, double z1, Color color) {
    for (final f in p.boxFaces(x, y, hx, hy, z0, z1)) {
      final light = f.light;
      mesh.quad(
        f.a,
        f.b,
        f.c,
        f.d,
        light == null
            ? Color.lerp(color, Colors.white, 0.22)!
            : Color.lerp(color, const Color(0xFF2A1A4A),
                (0.30 - light * 0.16).clamp(0.05, 0.5))!,
      );
    }
  }

  double _grown(TownBlock b) {
    // 1月から順に建つ
    final t = intro.value * 1.7 - b.dayFraction * 0.7;
    return Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final cam = camera.value;
    final p = TownProjection(
        cam.copyWith(yaw: cam.yaw + _introYaw(intro.value)), size.width, size.height);

    final ground = _Mesh();
    final slab = isDark ? const Color(0xFF4A4058) : const Color(0xFFF3DDF3);
    final empty = isDark ? const Color(0xFF5E5270) : const Color(0xFFE6C9EA);
    final islands = town.islands.toList()
      ..sort((a, b) => p.depth(a.x, a.y).compareTo(p.depth(b.x, b.y)));
    for (final island in islands) {
      _box(ground, p, island.x, island.y, DiaryTown.islandWidth / 2,
          DiaryTown.islandDepth / 2, -_slab, 0, slab);
      for (final d in island.days) {
        const h = 0.34;
        ground.quad(
          p.project(d.dx - h, d.dy - h, 0),
          p.project(d.dx + h, d.dy - h, 0),
          p.project(d.dx + h, d.dy + h, 0),
          p.project(d.dx - h, d.dy + h, 0),
          empty,
        );
      }
    }
    ground.paint(canvas);
    final mesh = _Mesh();
    for (final i in p.backToFront(town.blocks)) {
      final b = town.blocks[i];
      final h = b.height * _grown(b);
      if (h <= 0.01) continue;
      _box(mesh, p, b.x, b.y, DiaryTown.blockHalf, DiaryTown.blockHalf, 0, h,
          townMoodColor(b.entry.mood));
    }
    mesh.paint(canvas);
    // 前の島のブロックに隠れないよう、ブロックより後に書く
    for (final island in town.islands) {
      _paintLabel(canvas, p, island);
    }

    final i = selected;
    if (i != null && i < town.blocks.length) {
      _paintPin(canvas, p, town.blocks[i]);
    }
  }

  /// 月の名前を、見ている側の島のふちに、地面に寝かせて書く。
  /// 向きによっては前の島のブロックに重なるので、下に背景色の札を敷く
  void _paintLabel(Canvas canvas, TownProjection p, TownIsland island) {
    final quarter = (p.camera.yaw / (math.pi / 2)).round();
    final a = -quarter * math.pi / 2;
    final edge = quarter.isEven
        ? DiaryTown.islandDepth / 2
        : DiaryTown.islandWidth / 2;
    // 島の手前のすき間のまん中（回した向きに合わせる）
    final dx = -math.sin(a) * (edge + 1.0), dy = math.cos(a) * (edge + 1.0);
    final o = p.project(island.x + dx, island.y + dy, -_slab);
    final right = p.project(island.x + dx + math.cos(a),
            island.y + dy + math.sin(a), -_slab) -
        o;
    final flat = p.project(island.x + dx - math.sin(a),
            island.y + dy + math.cos(a), -_slab) -
        o;
    // 低い角度から見ると文字がつぶれて読めないので、起こして書く
    final sinP = math.sin(p.camera.pitch);
    final down = Offset(flat.dx, flat.dy * math.max(1, 0.75 / sinP));
    const px = 20.0;
    final text = TextPainter(
      text: TextSpan(
        text: labels[island.month - 1],
        style: TextStyle(
          fontSize: px,
          height: 1,
          fontWeight: FontWeight.w900,
          color: AppTheme.textColor(isDark),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    const k = 1.7 / px;
    canvas
      ..save()
      ..transform(Float64List.fromList([
        right.dx * k, right.dy * k, 0, 0, //
        down.dx * k, down.dy * k, 0, 0, //
        0, 0, 1, 0, //
        o.dx, o.dy, 0, 1,
      ]));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset.zero,
            width: text.width + px * 0.6,
            height: text.height + px * 0.3),
        const Radius.circular(px * 0.4),
      ),
      Paint()
        ..color = (isDark ? AppTheme.darkBg : AppTheme.lightBg)
            .withValues(alpha: 0.85),
    );
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
    canvas.restore();
    text.dispose();
  }

  /// えらんでいる日の目印（気分の絵文字のふきだし）
  void _paintPin(Canvas canvas, TownProjection p, TownBlock b) {
    final top = p.project(b.x, b.y, b.height * _grown(b));
    const r = 17.0;
    final c = top - const Offset(0, r + 9);
    final bubble = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r))
      ..addPolygon([c + const Offset(-7, r - 4), top, c + const Offset(7, r - 4)],
          true);
    canvas
      ..drawShadow(bubble, Colors.black, 4, false)
      ..drawPath(bubble, Paint()..color = Colors.white);
    final text = TextPainter(
      text: TextSpan(
          text: b.entry.mood.isEmpty ? '🫥' : b.entry.mood,
          style: const TextStyle(fontSize: 21)),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, c - Offset(text.width / 2, text.height / 2));
    text.dispose();
  }

  @override
  bool shouldRepaint(_TownPainter old) =>
      old.town != town ||
      old.selected != selected ||
      old.isDark != isDark ||
      old.labels != labels;
}
