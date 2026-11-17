/// Most portions the counter of the entry form reaches.
const maxPortions = 20;

/// Portions after a tap on + ([up]) or − from [count], which typed grams
/// can leave between two whole numbers: the next whole number up or down,
/// from 1 to [maxPortions].
int stepPortions(double count, {required bool up}) {
  // Tolerates the rounding of a count computed from grams.
  const tolerance = 1e-9;
  final next = up
      ? (count + tolerance).floor() + 1
      : (count - tolerance).ceil() - 1;
  return next.clamp(1, maxPortions);
}
