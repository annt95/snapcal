import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:snapcal/features/history/domain/week_summary.dart';

/// One day's bar: [mid] is the middle of the day's calorie range, [low] and
/// [high] its ends. All null for a day without meals (nothing is drawn).
class ChartBar {
  const ChartBar({required this.label, this.mid, this.low, this.high});

  /// What a screen reader says for the day. Built by the caller so that, with
  /// numbers hidden, it carries none.
  final String label;
  final double? mid;
  final double? low;
  final double? high;

  bool get hasData => mid != null && low != null && high != null;
}

/// Seven bars at the middle of each day's range, each with a thin line over
/// the whole range. Neutral colours only: no target line, no colour that
/// changes with the value, and no numbers on the axes (the figures are in the
/// day list below, behind the hide-numbers switch).
class WeekChartPainter extends CustomPainter {
  WeekChartPainter({
    required this.bars,
    required this.barColor,
    required this.rangeColor,
    required this.gridColor,
    required this.textDirection,
  });

  final List<ChartBar> bars;
  final Color barColor;
  final Color rangeColor;
  final Color gridColor;
  final TextDirection textDirection;

  /// The vertical scale: the highest top of any range, so every whisker fits.
  double get _ceiling {
    var top = 0.0;
    for (final b in bars) {
      if (b.hasData && b.high! > top) top = b.high!;
    }
    return top <= 0 ? 1 : top;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / bars.length;
    final base = size.height;
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    // Three quiet guide lines, unlabelled.
    for (final f in const [0.0, 0.5, 1.0]) {
      final y = base - (size.height - 1) * f;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final ceiling = _ceiling;
    double y(double v) => base - (v / ceiling) * (size.height - 1);
    final fill = Paint()..color = barColor;
    final line = Paint()
      ..color = rangeColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < bars.length; i++) {
      final b = bars[i];
      if (!b.hasData) continue;
      final cx = slot * (i + 0.5);
      final half = slot * 0.28;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(cx - half, y(b.mid!), cx + half, base),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        fill,
      );
      canvas.drawLine(Offset(cx, y(b.low!)), Offset(cx, y(b.high!)), line);
      for (final v in [b.low!, b.high!]) {
        canvas.drawLine(
          Offset(cx - half * 0.5, y(v)),
          Offset(cx + half * 0.5, y(v)),
          line,
        );
      }
    }
  }

  @override
  bool shouldRepaint(WeekChartPainter oldDelegate) =>
      oldDelegate.bars != bars ||
      oldDelegate.barColor != barColor ||
      oldDelegate.rangeColor != rangeColor ||
      oldDelegate.gridColor != gridColor;

  /// One node per day, so a screen reader walks the week day by day.
  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final slot = size.width / bars.length;
    return [
      for (var i = 0; i < bars.length; i++)
        CustomPainterSemantics(
          rect: Rect.fromLTWH(slot * i, 0, slot, size.height),
          properties: SemanticsProperties(
            label: bars[i].label,
            textDirection: textDirection,
          ),
        ),
    ];
  };

  @override
  bool shouldRebuildSemantics(WeekChartPainter oldDelegate) =>
      oldDelegate.bars != bars;
}

/// The chart for [days]: [label] gives the screen-reader text of each day.
class WeekBarChart extends StatelessWidget {
  const WeekBarChart({
    super.key,
    required this.days,
    required this.label,
    required this.dayInitial,
  });

  final List<DayTotal> days;
  final String Function(DayTotal day) label;

  /// Short weekday name under the bar ("M"); drawn as text, not semantics.
  final String Function(DayTotal day) dayInitial;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bars = [
      for (final d in days)
        d.hasMeals
            ? ChartBar(
                label: label(d),
                mid: d.kcal.mid,
                low: d.kcal.low,
                high: d.kcal.high,
              )
            : ChartBar(label: label(d)),
    ];
    return Column(
      children: [
        SizedBox(
          height: 140,
          child: CustomPaint(
            size: Size.infinite,
            painter: WeekChartPainter(
              bars: bars,
              barColor: scheme.secondaryContainer,
              rangeColor: scheme.onSurface,
              gridColor: scheme.outlineVariant,
              textDirection: Directionality.of(context),
            ),
          ),
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final d in days)
                Expanded(
                  child: Text(
                    dayInitial(d),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
