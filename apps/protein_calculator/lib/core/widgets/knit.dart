import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:protein_calculator/core/theme.dart';

/// Side of a stitch of the knitted tab bar of the Christmas theme.
const knitCell = 2.0;

const _white = Color(0xFFFFFFFF);

/// Darker wool under a colored stitch, so the blue does not show between
/// its two legs.
const _whiteWool = Color(0xFFBFC9F5);
const _redWool = Color(0xFFA3172B);

/// Icons of the tab bar knitted stitch by stitch, `#` for a stitch, 17 by
/// 17: the Lucide icons of the tabs (and the shaker of the today tab) traced
/// with lines one stitch wide, centered: the shaker, heavy at the top, by its
/// weight, a stitch lower than by its edges.
abstract final class KnitMotifs {
  static const today = [
    '.................',
    '..........###....',
    '....###..#...#...',
    '....###..#...#...',
    '....#########....',
    '...#.........#...',
    '..#############..',
    '..#.#.#.#.#.#.#..',
    '..#############..',
    '...#.........#...',
    '...#.........#...',
    '....#.##....#....',
    '....##..#..##....',
    '....#....##.#....',
    '....#.......#....',
    '.....#.....#.....',
    '......#####......',
  ];

  static const products = [
    '.................',
    '.................',
    '......#...#......',
    '.....#.....#.....',
    '....#.......#....',
    '...#.........#...',
    '..#...........#..',
    '.###############.',
    '..#...#...#...#..',
    '..#...#...#...#..',
    '..#...#...#...#..',
    '...###########...',
    '...#..#...#..#...',
    '...#..#...#..#...',
    '....#########....',
    '.................',
    '.................',
  ];

  static const history = [
    '.................',
    '.#....#####......',
    '.#..##.....##....',
    '.#.#.........#...',
    '.##...........#..',
    '.#......#.....#..',
    '.#####..#......#.',
    '........#......#.',
    '.#......#......#.',
    '.#.......#.....#.',
    '.#........##...#.',
    '..#...........#..',
    '..#...........#..',
    '...#.........#...',
    '....##.....##....',
    '......#####......',
    '.................',
  ];

  static const stats = [
    '.................',
    '.#...............',
    '.#...............',
    '.#.......#.......',
    '.#.......#.......',
    '.#.......#.......',
    '.#.......#..#....',
    '.#.......#..#....',
    '.#.......#..#....',
    '.#.......#..#....',
    '.#...#...#..#....',
    '.#...#...#..#....',
    '.#...#...#..#....',
    '.#...............',
    '..#..............',
    '...#############.',
    '.................',
  ];

  static const menu = [
    '.................',
    '.................',
    '.................',
    '.................',
    '..#############..',
    '.................',
    '.................',
    '.................',
    '..#############..',
    '.................',
    '.................',
    '.................',
    '..#############..',
    '.................',
    '.................',
    '.................',
    '.................',
  ];

  static const plus = [
    '.................',
    '.................',
    '.................',
    '........#........',
    '........#........',
    '........#........',
    '........#........',
    '........#........',
    '...###########...',
    '........#........',
    '........#........',
    '........#........',
    '........#........',
    '........#........',
    '.................',
    '.................',
    '.................',
  ];

  /// The [plus] turned an eighth of a turn: the cross that closes.
  static const cross = [
    '.................',
    '.................',
    '.................',
    '.................',
    '...##.......##...',
    '....##.....##....',
    '.....##...##.....',
    '......##.##......',
    '.......###.......',
    '.......###.......',
    '......##.##......',
    '.....##...##.....',
    '....##.....##....',
    '...##.......##...',
    '.................',
    '.................',
    '.................',
  ];

  /// Choices of the add button, on the back of the bar: an entry.
  static const utensils = [
    '.................',
    '...#.#.#......#..',
    '...#.#.#.....##..',
    '...#.#.#....#.#..',
    '...#.#.#....#.#..',
    '...#.#.#....#.#..',
    '....###.....#.#..',
    '.....#......#.#..',
    '.....#......###..',
    '.....#........#..',
    '.....#........#..',
    '.....#........#..',
    '.....#........#..',
    '.....#........#..',
    '.....#........#..',
    '.....#........#..',
    '.................',
  ];

  /// A recipe: a pot, its lid laid flat, clearer in stitches.
  static const cookingPot = [
    '.................',
    '.................',
    '.................',
    '.......###.......',
    '.......#.#.......',
    '..#############..',
    '.................',
    '.###############.',
    '...#.........#...',
    '...#.........#...',
    '...#.........#...',
    '...#.........#...',
    '...#.........#...',
    '....#########....',
    '.................',
    '.................',
    '.................',
  ];
}

/// Two legs of a stitch, as a V, in a cell at the origin.
final Path _stitch = () {
  Path leg(double x, double angle) {
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: knitCell * 0.48,
      height: knitCell * 0.96,
    );
    final matrix = Matrix4.identity()
      ..translateByDouble(x, knitCell / 2, 0, 1)
      ..rotateZ(angle);
    return (Path()..addOval(rect)).transform(matrix.storage);
  }

  const angle = 24 * pi / 180;
  return Path()
    ..addPath(leg(knitCell * 0.28, -angle), Offset.zero)
    ..addPath(leg(knitCell * 0.72, angle), Offset.zero);
}();

/// Paints [size] in stitches on [base] wool: the color [colorAt] gives a
/// cell, or else [stitch], the color of the plain knitting. The cells start
/// at [origin], at most one cell before the top left corner, so that a cell
/// can sit right in the middle, see [_origin].
void _paintStitches(
  Canvas canvas,
  Size size,
  Color? Function(int row, int col) colorAt, {
  required Color base,
  required Color stitch,
  Offset origin = Offset.zero,
}) {
  final rows = ((size.height - origin.dy) / knitCell).ceil();
  final cols = ((size.width - origin.dx) / knitCell).ceil();
  final legs = <Color, Path>{};
  final wool = <Color, Path>{};
  for (var row = 0; row < rows; row++) {
    for (var col = 0; col < cols; col++) {
      final offset = origin + Offset(col * knitCell, row * knitCell);
      final color = colorAt(row, col);
      if (color != null) {
        (wool[color == _white ? _whiteWool : _redWool] ??= Path()).addRect(
          offset & const Size(knitCell, knitCell),
        );
      }
      (legs[color ?? stitch] ??= Path()).addPath(_stitch, offset);
    }
  }
  canvas.drawRect(Offset.zero & size, Paint()..color = base);
  for (final MapEntry(key: color, value: path) in wool.entries) {
    canvas.drawPath(path, Paint()..color = color);
  }
  for (final MapEntry(key: color, value: path) in legs.entries) {
    canvas.drawPath(path, Paint()..color = color);
  }
}

/// Where the cells start along a [length], so that one of them sits right
/// in its middle: the odd motifs then center on it to the pixel.
double _origin(double length) =>
    (length / 2 - knitCell / 2) % knitCell - knitCell;

/// Index of the cell, starting at [origin], whose center is closest to
/// [pixels].
int _cellAt(double pixels, double origin) =>
    ((pixels - knitCell / 2 - origin) / knitCell).round();

/// Puts [motif], centered on the cell ([row], [col]), into [cells].
void _stamp(
  Map<(int, int), Color> cells,
  List<String> motif,
  int row,
  int col,
  Color color,
) {
  final top = row - motif.length ~/ 2;
  final left = col - motif.first.length ~/ 2;
  for (final (r, line) in motif.indexed) {
    for (var c = 0; c < line.length; c++) {
      if (line[c] == '#') cells[(top + r, left + c)] = color;
    }
  }
}

/// The pill of the tab bar knitted for Christmas: blue wool, a row of white
/// dots along each long edge, the tab icons in white, and the selected tab
/// on a patch of red wool, shaped like the usual selection. Laid out like
/// the tabs of the pill: [padding] around them and [gap] between two of them.
///
/// The knitting without the patch is recorded once, see [_StillKnit]: only
/// the patch is knitted again at each frame of its slide.
class KnitTabBackground extends CustomPainter {
  KnitTabBackground({
    required this.colors,
    required this.proteinColors,
    required this.motifs,
    required this.selection,
    required this.vertical,
    required this.padding,
    required this.gap,
  });

  final AppColors colors;

  /// Wool of the knitting.
  final ProteinColors proteinColors;

  /// Motif of each tab, in order.
  final List<List<String>> motifs;

  /// Index of the selected tab, between two while the patch slides.
  final double selection;
  final bool vertical;
  final double padding;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = _TabGrid(
      size: size,
      count: motifs.length,
      vertical: vertical,
      padding: padding,
      gap: gap,
    );
    final still = _StillKnit.of(this, size, grid);
    canvas.drawPicture(still.picture);

    // The red patch: the stitches whose middle falls in the pill of the
    // usual selection, inside the padding of the bar; the icons stay white
    // over it.
    final start = grid.tabStart(selection);
    final patch = RRect.fromLTRBR(
      start,
      padding,
      start + grid.tab,
      grid.thickness - padding,
      Radius.circular(min(grid.tab, grid.thickness - 2 * padding) / 2),
    );
    final wool = Path();
    final legs = Path();
    for (
      var m = _cellAt(start, grid.mainOrigin) - 1;
      m <= _cellAt(start + grid.tab, grid.mainOrigin) + 1;
      m++
    ) {
      for (var c = 0; c < grid.crossCells; c++) {
        final middle = Offset(
          grid.mainOrigin + m * knitCell + knitCell / 2,
          grid.crossOrigin + c * knitCell + knitCell / 2,
        );
        final cell = grid.cell(m, c);
        if (!patch.contains(middle) || still.icons.contains(cell)) continue;
        final offset = grid.offsetOf(cell);
        wool.addRect(offset & const Size(knitCell, knitCell));
        legs.addPath(_stitch, offset);
      }
    }
    canvas
      ..drawPath(wool, Paint()..color = _redWool)
      ..drawPath(legs, Paint()..color = colors.accent);
  }

  @override
  bool shouldRepaint(KnitTabBackground old) =>
      old.selection != selection ||
      old.colors != colors ||
      old.proteinColors != proteinColors ||
      old.vertical != vertical ||
      old.motifs != motifs ||
      old.padding != padding ||
      old.gap != gap;
}

/// The cells of the knitted tab bar, along it (main) and across it (cross).
class _TabGrid {
  _TabGrid({
    required Size size,
    required int count,
    required this.vertical,
    required double padding,
    required double gap,
  }) : length = vertical ? size.height : size.width,
       thickness = vertical ? size.width : size.height {
    tab = (length - 2 * padding - gap * (count - 1)) / count;
    _padding = padding;
    _gap = gap;
    // Across the bar, a cell in the middle.
    crossOrigin = _origin(thickness);
    crossCells = ((thickness - crossOrigin) / knitCell).ceil();
    crossCenter = _cellAt(thickness / 2, crossOrigin);
    // Along the bar, the start of the cells that puts the middles of the
    // tabs closest to the middles of cells: the tabs are not a whole number
    // of cells apart.
    middles = [
      for (var i = 0; i < count; i++) tabStart(i.toDouble()) + tab / 2,
    ];
    double misfit(double origin) => middles
        .map((m) {
          final off = (m - knitCell / 2 - origin) % knitCell;
          return pow(min(off, knitCell - off), 2).toDouble();
        })
        .fold(0.0, (a, b) => a + b);
    mainOrigin = [for (var k = 0; k < 8; k++) -knitCell + k * knitCell / 8]
        .reduce((a, b) => misfit(a) <= misfit(b) ? a : b);
    mainCells = ((length - mainOrigin) / knitCell).ceil();
  }

  final bool vertical;
  final double length;
  final double thickness;
  late final double tab;
  late final double _padding;
  late final double _gap;
  late final double crossOrigin;
  late final int crossCells;
  late final int crossCenter;
  late final List<double> middles;
  late final double mainOrigin;
  late final int mainCells;

  double tabStart(double index) => _padding + index * (tab + _gap);

  /// The (row, col) of the cell ([main], [cross]).
  (int, int) cell(int main, int cross) =>
      vertical ? (main, cross) : (cross, main);

  /// Where the cells start, as rows and columns.
  Offset get origin => vertical
      ? Offset(crossOrigin, mainOrigin)
      : Offset(mainOrigin, crossOrigin);

  Offset offsetOf((int, int) cell) =>
      origin + Offset(cell.$2 * knitCell, cell.$1 * knitCell);
}

/// The knitting of the tab bar without its red patch, recorded once for a
/// size, colors and layout: the patch slides over it.
class _StillKnit {
  _StillKnit(this.key, this.picture, this.icons);

  final Object key;
  final ui.Picture picture;

  /// Cells of the icons, which the patch leaves white.
  final Set<(int, int)> icons;

  static _StillKnit? _last;

  static _StillKnit of(KnitTabBackground bar, Size size, _TabGrid grid) {
    final key = (
      size,
      bar.colors,
      bar.proteinColors,
      bar.motifs,
      bar.vertical,
      bar.padding,
      bar.gap,
    );
    final last = _last;
    if (last != null && last.key == key) return last;

    final cells = <(int, int), Color>{};
    // The dots along the long edges.
    for (var main = 1; main < grid.mainCells - 1; main += 3) {
      cells[grid.cell(main, 1)] = _white;
      cells[grid.cell(main, grid.crossCells - 2)] = _white;
    }
    // The icons, upright whatever the direction of the bar.
    final icons = <(int, int), Color>{};
    for (final (index, motif) in bar.motifs.indexed) {
      final main = _cellAt(grid.middles[index], grid.mainOrigin);
      final (row, col) = grid.cell(main, grid.crossCenter);
      _stamp(icons, motif, row, col, _white);
    }
    cells.addAll(icons);

    final recorder = ui.PictureRecorder();
    _paintStitches(
      Canvas(recorder),
      size,
      (row, col) => cells[(row, col)],
      base: bar.proteinColors.knitBase,
      stitch: bar.proteinColors.knitStitch,
      origin: grid.origin,
    );
    last?.picture.dispose();
    return _last = _StillKnit(key, recorder.endRecording(), icons.keys.toSet());
  }
}

/// The back of the knitted tab bar, which the add button turns over: the
/// blue wool and the dots along the edges of [KnitTabBackground], a line of
/// dots across the bar between two choices, and the icon of each choice in
/// white, knitted where the widget [icons] holds its place, centered on it.
/// [box] holds the place of the whole back: the icons are found in it once
/// laid out, beside their names.
class KnitMenuBackground extends CustomPainter {
  KnitMenuBackground({
    required this.colors,
    required this.vertical,
    required this.box,
    required this.icons,
  });

  final ProteinColors colors;
  final bool vertical;
  final GlobalKey box;

  /// Each choice: the place of its icon, and its motif.
  final List<(GlobalKey, List<String>)> icons;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = _TabGrid(
      size: size,
      count: icons.length,
      vertical: vertical,
      padding: 0,
      gap: 0,
    );
    final cells = <(int, int), Color>{};
    for (var main = 1; main < grid.mainCells - 1; main += 3) {
      cells[grid.cell(main, 1)] = _white;
      cells[grid.cell(main, grid.crossCells - 2)] = _white;
    }
    for (var index = 1; index < icons.length; index++) {
      final main = _cellAt(grid.tabStart(index.toDouble()), grid.mainOrigin);
      for (var cross = 5; cross < grid.crossCells - 5; cross += 2) {
        cells[grid.cell(main, cross)] = _white;
      }
    }
    final back = box.currentContext?.findRenderObject() as RenderBox?;
    for (final (key, motif) in icons) {
      final place = key.currentContext?.findRenderObject() as RenderBox?;
      if (back == null || place == null || !place.hasSize) continue;
      final center = place.localToGlobal(
        place.size.center(Offset.zero),
        ancestor: back,
      );
      final origin = grid.origin;
      _stamp(
        cells,
        motif,
        _cellAt(center.dy, origin.dy),
        _cellAt(center.dx, origin.dx),
        _white,
      );
    }
    _paintStitches(
      canvas,
      size,
      (row, col) => cells[(row, col)],
      base: colors.knitBase,
      stitch: colors.knitStitch,
      origin: grid.origin,
    );
  }

  @override
  bool shouldRepaint(KnitMenuBackground old) =>
      old.colors != colors ||
      old.vertical != vertical ||
      old.box != box ||
      old.icons.length != icons.length;
}

/// The round add button knitted in red, with a white plus in its middle.
class KnitButtonPainter extends CustomPainter {
  KnitButtonPainter(this.colors, {this.motif = KnitMotifs.plus});

  final AppColors colors;

  /// Knitted in white on the red, [KnitMotifs.plus] or [KnitMotifs.cross].
  final List<String> motif;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(_origin(size.width), _origin(size.height));
    final cells = <(int, int), Color>{};
    _stamp(
      cells,
      motif,
      _cellAt(size.height / 2, origin.dy),
      _cellAt(size.width / 2, origin.dx),
      _white,
    );
    _paintStitches(
      canvas,
      size,
      (row, col) => cells[(row, col)] ?? colors.accent,
      base: _redWool,
      stitch: colors.accent,
      origin: origin,
    );
  }

  @override
  bool shouldRepaint(KnitButtonPainter old) =>
      old.colors != colors || old.motif != motif;
}
