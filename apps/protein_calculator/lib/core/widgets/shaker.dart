import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:protein_calculator/core/domain/day_slot.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/widgets/snow.dart';

/// One entry shown as a layer in the shaker.
@immutable
class ShakerLayer {
  const ShakerLayer({required this.grams, required this.slot});

  final double grams;
  final DaySlot slot;

  @override
  bool operator ==(Object other) =>
      other is ShakerLayer && other.grams == grams && other.slot == slot;

  @override
  int get hashCode => Object.hash(grams, slot);
}

/// Live state of the liquid, driven by the phone motion: only the drawing
/// repaints when it changes, the widget tree does not rebuild.
class ShakerMotion extends ChangeNotifier {
  /// Angle of the liquid surface, in radians: it stays level while the
  /// phone tilts.
  double tilt = 0;

  /// How mixed the layers are, from 0 (separate) to 1 (fully mixed).
  double mix = 0;

  /// Advances while mixing, to animate the swirl and the bubbles.
  double phase = 0;

  /// Snow on the lid in the Christmas theme, from 0 to 1, see
  /// `paintSnowOnLid`: shaking makes it fall, then it settles again.
  double snow = 1;

  /// Seconds since the snow fell off, while it falls; null otherwise.
  double? snowFall;

  /// How much snow fell off, from 0 to 1.
  double fallenSnow = 0;

  void update({
    required double tilt,
    required double mix,
    required double phase,
    double? snow,
    double? snowFall,
    double? fallenSnow,
  }) {
    this.tilt = tilt;
    this.mix = mix;
    this.phase = phase;
    this.snow = snow ?? this.snow;
    this.snowFall = snowFall;
    this.fallenSnow = fallenSnow ?? this.fallenSnow;
    notifyListeners();
  }
}

/// Protein shaker filled with one layer per entry, graduated up to [goal].
///
/// The fill level animates when entries are added or removed, unless the
/// device asks to reduce animations. An optional [motion] tilts and mixes
/// the liquid.
class Shaker extends StatefulWidget {
  const Shaker({
    super.key,
    required this.layers,
    required this.goal,
    required this.semanticLabel,
    this.motion,
    this.maxGrams,
    this.showGoalLine = true,
    this.creatineDoses = 0,
    this.snowy = false,
  });

  final List<ShakerLayer> layers;
  final double goal;
  final String semanticLabel;
  final ShakerMotion? motion;

  /// Creatine doses of the day, settled at the bottom as a veil over the
  /// layers: they never raise the liquid.
  final int creatineDoses;

  /// Whether snow lies on the lid, for the Christmas theme.
  final bool snowy;

  /// Grams at the top of the graduations; by default the larger of the
  /// goal and the total. Content above it keeps the shaker full.
  final double? maxGrams;

  /// Whether the dashed goal line is drawn.
  final bool showGoalLine;

  /// Width / height ratio of the drawing.
  static const aspectRatio = 110 / 290;

  /// Empty space under the bottom of the drawing, as a fraction of its
  /// height, to align other widgets with the visible bottom of the shaker.
  static const bottomInset = (290 - 283.5) / 290;

  /// Empty space above the top of the handle, as a fraction of the height,
  /// to align other widgets with the visible top of the shaker.
  static const topInset = 10.6 / 290;

  @override
  State<Shaker> createState() => _ShakerState();
}

class _ShakerState extends State<Shaker> {
  /// Part of the day of the last top layer: once every layer is gone, the
  /// liquid still drains in its color.
  DaySlot _lastSlot = DaySlot.afternoon;

  @override
  Widget build(BuildContext context) {
    final layers = widget.layers;
    if (layers.isNotEmpty) _lastSlot = layers.last.slot;
    final total = layers.map((layer) => layer.grams).sum;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: widget.semanticLabel,
      image: true,
      child: AspectRatio(
        aspectRatio: Shaker.aspectRatio,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: total),
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, level, _) => RepaintBoundary(
            child: CustomPaint(
              painter: _ShakerPainter(
                layers: layers.isEmpty
                    ? [ShakerLayer(grams: 0, slot: _lastSlot)]
                    : layers,
                goal: widget.goal,
                level: level,
                colors: AppColors.of(context),
                proteinColors: ProteinColors.of(context),
                motion: widget.motion,
                maxGrams: widget.maxGrams,
                showGoalLine: widget.showGoalLine,
                creatineDoses: widget.creatineDoses,
                snowy: widget.snowy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShakerPainter extends CustomPainter {
  _ShakerPainter({
    required this.layers,
    required this.goal,
    required this.level,
    required this.colors,
    required this.proteinColors,
    required this.motion,
    required this.maxGrams,
    required this.showGoalLine,
    required this.creatineDoses,
    required this.snowy,
  }) : super(repaint: motion);

  final List<ShakerLayer> layers;
  final double goal;
  final double level;
  final AppColors colors;
  final ProteinColors proteinColors;
  final ShakerMotion? motion;
  final double? maxGrams;
  final bool showGoalLine;
  final int creatineDoses;
  final bool snowy;

  // Drawing coordinates, in a 110 x 290 box.
  static const _width = 110.0;
  static const _bottom = 280.0;
  static const _fillHeight = 184.0;

  /// Top of the body, under the lid.
  static const _bodyTop = 76.0;

  /// Height of the veil of one creatine dose: a twentieth of the graduated
  /// height, whatever the dose and the goal.
  static const _creatineHeight = _fillHeight * 0.05;
  static const _left = 10.0;
  static const _right = 100.0;
  static const _center = 55.0;

  static final _body = Path()
    ..moveTo(17, 76)
    ..lineTo(23, 270)
    ..quadraticBezierTo(24, 282, 36, 282)
    ..lineTo(74, 282)
    ..quadraticBezierTo(86, 282, 87, 270)
    ..lineTo(93, 76)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _width);

    final total = layers.map((layer) => layer.grams).sum;
    final range = maxGrams ?? max(goal, total);
    double y(double grams) => _bottom - min(grams, range) / range * _fillHeight;

    _paintContent(canvas, y, total);
    _paintGraduations(canvas, range, y);
    _paintLid(canvas);
    if (snowy) {
      paintSnowOnLid(
        canvas,
        colors,
        amount: motion?.snow ?? 1,
        fall: motion?.snowFall,
        fallen: motion?.fallenSnow ?? 0,
      );
    }
  }

  void _paintContent(Canvas canvas, double Function(double) y, double total) {
    canvas
      ..save()
      ..clipPath(_body)
      ..drawRect(
        const Rect.fromLTWH(0, 0, _width, 290),
        Paint()..color = proteinColors.shakerInside,
      );

    final tilt = motion?.tilt ?? 0;
    final mix = motion?.mix ?? 0;
    final phase = motion?.phase ?? 0;
    final slope = tan(tilt);

    // Height of the boundary between two layers, or of the surface, at x:
    // tilted with the phone, waving while the layers mix.
    double boundary(double grams, int index, double x, {bool surface = false}) {
      var value = y(grams) - (x - _center) * slope;
      if (surface) value -= 3 * sin((x - _left) / (_right - _left) * 2 * pi);
      if (mix > 0) value += sin(x * 0.12 + phase + index * 1.7) * 6 * mix;
      return value;
    }

    List<Offset> line(double grams, int index, {bool surface = false}) => [
      for (var x = _left; x <= _right; x += 5)
        Offset(x, boundary(grams, index, x, surface: surface)),
    ];

    // Creatine dissolves in the mix, tinting it, and settles again after.
    final mixed = creatineDoses > 0
        ? Color.lerp(
            _averageColor(total),
            proteinColors.creatineFill,
            0.2 * mix,
          )!
        : _averageColor(total);
    final separator = Paint()
      ..color = AppColors.ink.withValues(alpha: 0.25 * (1 - mix))
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    var start = 0.0;
    for (var i = 0; i < layers.length && start < level; i++) {
      final layer = layers[i];
      final fullEnd = start + layer.grams;
      // While the level goes down, the top layer follows it instead of
      // stopping at once at its new size.
      final end = i == layers.length - 1 ? level : min(fullEnd, level);
      final isTop = end >= level;

      final upper = line(end, i + 1, surface: isTop);
      final lower = i == 0
          ? [const Offset(_right, 290), const Offset(_left, 290)]
          : line(start, i).reversed.toList();
      final color = Color.lerp(proteinColors.slot(layer.slot), mixed, mix)!;
      canvas.drawPath(
        Path()..addPolygon([...upper, ...lower], true),
        Paint()..color = color,
      );
      if (i > 0 && mix < 1) {
        canvas.drawPath(Path()..addPolygon(line(start, i), false), separator);
      }
      start = fullEnd;
    }

    if (creatineDoses > 0 && mix < 1) {
      _paintCreatine(
        canvas,
        slope,
        mix,
        level > 0 ? line(level, layers.length, surface: true) : null,
      );
    }
    if (mix > 0 && level > 0) _paintBubbles(canvas, y(level), mix, phase);
    canvas.restore();
  }

  /// Veil of the creatine doses at the bottom, over the layers, one stratum
  /// per dose, all as translucent so the layers show through each the
  /// same, tilted with the liquid. Above the [surface] of the protein,
  /// if any, it is paler, so the level of the protein stays readable.
  void _paintCreatine(
    Canvas canvas,
    double slope,
    double mix,
    List<Offset>? surface,
  ) {
    List<Offset> boundary(double height) => [
      for (var x = _left; x <= _right; x += 5)
        Offset(x, height - (x - _center) * slope),
    ];

    void strata(double opacity) {
      final fade = opacity * (1 - mix);
      final separator = Paint()
        ..color = AppColors.ink.withValues(alpha: 0.25 * fade)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;
      for (var k = 0; k < creatineDoses; k++) {
        final bottom = _bottom - k * _creatineHeight;
        if (bottom <= _bodyTop) break;
        final lower = k == 0
            ? [const Offset(_right, 290), const Offset(_left, 290)]
            : boundary(bottom).reversed.toList();
        canvas.drawPath(
          Path()..addPolygon([
            ...boundary(bottom - _creatineHeight),
            ...lower,
          ], true),
          Paint()
            ..color = proteinColors.creatineFill.withValues(alpha: 0.45 * fade),
        );
        if (k > 0) {
          canvas.drawPath(
            Path()..addPolygon(boundary(bottom), false),
            separator,
          );
        }
      }
    }

    if (surface == null) {
      strata(1);
      return;
    }
    canvas
      ..save()
      ..clipPath(
        Path()..addPolygon([
          ...surface,
          const Offset(_right, 290),
          const Offset(_left, 290),
        ], true),
      );
    strata(1);
    canvas
      ..restore()
      ..save()
      ..clipPath(
        Path()..addPolygon([
          ...surface,
          const Offset(_right, 0),
          const Offset(_left, 0),
        ], true),
      );
    strata(0.35);
    canvas.restore();
  }

  /// Color of the whole content, each layer weighted by its grams.
  Color _averageColor(double total) {
    if (total == 0) return proteinColors.slot(DaySlot.afternoon);
    var r = 0.0, g = 0.0, b = 0.0;
    for (final layer in layers) {
      final color = proteinColors.slot(layer.slot);
      final weight = layer.grams / total;
      r += color.r * weight;
      g += color.g * weight;
      b += color.b * weight;
    }
    return Color.from(alpha: 1, red: r, green: g, blue: b);
  }

  /// Bubbles rising through the liquid while it is shaken.
  void _paintBubbles(Canvas canvas, double surface, double mix, double phase) {
    final height = _bottom - surface;
    if (height < 8) return;
    final bubble = creatineDoses > 0
        ? Color.lerp(Colors.white, proteinColors.creatineFill, 0.5)!
        : Colors.white;
    final paint = Paint()..color = bubble.withValues(alpha: 0.35 * mix);
    for (var i = 0; i < 12; i++) {
      final x = 20 + (i * 37 % 70).toDouble();
      final rise = (phase * 14 + i * 29) % height;
      canvas.drawCircle(Offset(x, _bottom - rise), 1.5 + i % 3, paint);
    }
  }

  void _paintGraduations(
    Canvas canvas,
    double range,
    double Function(double) y,
  ) {
    canvas.drawPath(
      _body,
      Paint()
        ..color = colors.structure
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawLine(
      const Offset(83, 96),
      const Offset(80, 250),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    final tick = Paint()
      ..color = colors.structure.withValues(alpha: 0.75)
      ..strokeWidth = 1.5;
    // At most about 40 ticks, however large the day's total.
    final step = range <= 200 ? 10.0 : 50.0 * (range / 2000).ceil();
    for (var grams = step; grams <= range; grams += step) {
      final major = grams % 50 == 0 || grams == goal;
      canvas.drawLine(
        Offset(27, y(grams)),
        Offset(major ? 39 : 33, y(grams)),
        tick,
      );
    }

    if (!showGoalLine) return;
    final goalLine = Paint()
      ..color = colors.structure
      ..strokeWidth = 1.5;
    for (var x = 20.0; x < 90; x += 8) {
      canvas.drawLine(Offset(x, y(goal)), Offset(x + 4, y(goal)), goalLine);
    }
  }

  void _paintLid(Canvas canvas) {
    final lid = Paint()..color = colors.structure;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(13, 54, 84, 24),
        const Radius.circular(5),
      ),
      lid,
    );
    final ridge = Paint()
      ..color = colors.background.withValues(alpha: 0.55)
      ..strokeWidth = 1.5;
    for (var x = 19.0; x < 94; x += 6) {
      canvas.drawLine(Offset(x, 58), Offset(x, 74), ridge);
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(19, 54)
          ..quadraticBezierTo(19, 38, 34, 38)
          ..lineTo(76, 38)
          ..quadraticBezierTo(91, 38, 91, 54)
          ..close(),
        lid,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(25, 26, 24, 14),
          const Radius.circular(4),
        ),
        lid,
      )
      ..drawPath(
        Path()
          ..moveTo(64, 41)
          ..lineTo(64, 24)
          ..quadraticBezierTo(64, 12, 75, 12)
          ..quadraticBezierTo(86, 12, 86, 24)
          ..lineTo(86, 37),
        Paint()
          ..color = colors.structure
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
  }

  @override
  bool shouldRepaint(_ShakerPainter old) =>
      old.level != level ||
      old.goal != goal ||
      old.maxGrams != maxGrams ||
      old.showGoalLine != showGoalLine ||
      old.colors != colors ||
      old.proteinColors != proteinColors ||
      old.motion != motion ||
      old.creatineDoses != creatineDoses ||
      old.snowy != snowy ||
      !_sameLayers(old.layers, layers);

  static bool _sameLayers(List<ShakerLayer> a, List<ShakerLayer> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
