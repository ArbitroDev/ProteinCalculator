/// The Christmas season, when the app dresses for Christmas if the user
/// leaves it on: from December 1 to 25, in app days.
bool isChristmasSeason(int dayKey) {
  final month = dayKey ~/ 100 % 100;
  final day = dayKey % 100;
  return month == 12 && day <= 25;
}

/// The December that a month shared from the app day [dayKey] still shows
/// dressed for Christmas once the season is over: from December 26 to
/// January 1, the one just ended, so that its first 25 days keep their
/// baubles; null on the other days.
DateTime? sharedChristmasMonth(int dayKey) {
  final year = dayKey ~/ 10000;
  final month = dayKey ~/ 100 % 100;
  final day = dayKey % 100;
  if (month == 12 && day > 25) return DateTime(year, 12);
  if (month == 1 && day == 1) return DateTime(year - 1, 12);
  return null;
}

/// Days left until Christmas from the app day [dayKey] of the season: 24 on
/// December 1, 0 on Christmas day.
int daysUntilChristmas(int dayKey) => 25 - dayKey % 100;

/// When the Christmas season of the app day [dayKey] ends: December 26 at
/// [dayStartHour], when its first app day starts.
DateTime christmasSeasonEnd(int dayKey, int dayStartHour) =>
    DateTime(dayKey ~/ 10000, 12, 26, dayStartHour);
