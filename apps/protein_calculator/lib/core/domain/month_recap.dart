import 'package:protein_calculator/core/domain/app_day.dart';

/// Last day of the month that Today offers to share the recap of the month
/// just ended.
const monthRecapLastDay = 10;

/// Key of the month of [month]: 202611 for November 2026.
int monthKeyOf(DateTime month) => month.year * 100 + month.month;

/// The month whose recap Today offers on the app day [todayKey]: the one
/// just ended, from the 1st to the [monthRecapLastDay]th, if the app was
/// used then, from [firstAppDayKey], and its recap is not [done], shared or
/// dismissed; null otherwise.
DateTime? monthRecapToOffer(
  int todayKey, {
  required int firstAppDayKey,
  int? done,
}) {
  if (todayKey % 100 > monthRecapLastDay) return null;
  final today = dateOfDayKey(todayKey);
  final month = DateTime(today.year, today.month - 1);
  final lastKey = dayKeyOfDate(DateTime(today.year, today.month, 0));
  if (firstAppDayKey > lastKey || done == monthKeyOf(month)) return null;
  return month;
}
