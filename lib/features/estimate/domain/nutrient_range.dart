/// Smallest allowed half-width of a range, relative to its midpoint (+-20%).
const double kMinRelativeHalfWidth = 0.20;

/// Rounding steps, always applied outward (low down, high up).
const double kKcalRoundStep = 10;
const double kGramsRoundStep = 5;
const double kMacroRoundStep = 1;

/// A low-high range of a non-negative amount. The single authority for how
/// wide an estimate must be and how it is rounded (`widened`, `roundedOutward`):
/// no other file widens or rounds a range.
class NutrientRange {
  const NutrientRange(this.low, this.high)
    : assert(low >= 0 && low <= high, 'need 0 <= low <= high');

  /// Swaps a reversed pair and clamps negatives to 0.
  factory NutrientRange.ordered(num a, num b) {
    final x = a.toDouble();
    final y = b.toDouble();
    final lo = x <= y ? x : y;
    final hi = x <= y ? y : x;
    return NutrientRange(lo < 0 ? 0 : lo, hi < 0 ? 0 : hi);
  }

  static const zero = NutrientRange(0, 0);

  final double low;
  final double high;

  double get mid => (low + high) / 2;

  /// A range narrower than +-[minHalfWidth] around its midpoint becomes
  /// exactly +-[minHalfWidth] around it; anything else is unchanged. A model
  /// that says "500 kcal" is claiming more precision than a photo can give.
  NutrientRange widened({double minHalfWidth = kMinRelativeHalfWidth}) {
    final m = mid;
    if (m == 0) return zero;
    if ((high - low) / 2 < minHalfWidth * m) {
      return NutrientRange(m * (1 - minHalfWidth), m * (1 + minHalfWidth));
    }
    return this;
  }

  /// A range whose high end is above [max] is scaled down so that high is
  /// exactly [max]. Scaling keeps the low/high ratio, so a range that
  /// [widened] made +-20% stays +-20%. Used after widening, because widening
  /// a value near a bound can push the high end past what the meal log
  /// accepts on reload.
  NutrientRange cappedAt(double max) {
    assert(max > 0, 'max must be positive');
    if (high <= max) return this;
    return scaled(max / high);
  }

  NutrientRange scaled(double factor) {
    assert(factor >= 0, 'factor must not be negative');
    return NutrientRange(low * factor, high * factor);
  }

  /// Low rounds down and high rounds up to a multiple of [step], so rounding
  /// never narrows a range that [widened] already made wide enough. The
  /// epsilon keeps 400.00000000000006 from jumping a whole step.
  NutrientRange roundedOutward(double step) {
    const eps = 1e-9;
    final lo = (low / step + eps).floor() * step;
    final hi = (high / step - eps).ceil() * step;
    return NutrientRange(lo < 0 ? 0 : lo, hi < lo ? lo : hi);
  }

  NutrientRange operator +(NutrientRange other) =>
      NutrientRange(low + other.low, high + other.high);

  List<double> toJson() => [low, high];

  @override
  bool operator ==(Object other) =>
      other is NutrientRange && other.low == low && other.high == high;

  @override
  int get hashCode => Object.hash(low, high);

  @override
  String toString() => 'NutrientRange($low, $high)';
}
