import 'dart:math';

// The middle of Italy: the plant's exact place is not known. Elsewhere in the country the
// sun is at most a few degrees higher or lower.
const _latitude = 42.0;
const _longitude = 12.5;

// Below this height, in degrees, panels make next to nothing and the inverter may sleep.
const _darkBelow = 5.0;

const _hour = Duration(hours: 1);

/// Whether the sun is down, or barely up, during the whole hour that begins at [start].
bool isDarkHour(DateTime start) => max(_sunHeight(start), _sunHeight(start.add(_hour))) < _darkBelow;

/// Height of the sun above the horizon in degrees, good to about one degree.
double _sunHeight(DateTime moment) {
  final utc = moment.toUtc();
  final dayOfYear = utc.difference(DateTime.utc(utc.year)).inDays + 1;
  final season = 2 * pi * (dayOfYear - 81) / 365;
  final declination = _radians(23.45) * sin(season);
  final clockError = 9.87 * sin(2 * season) - 7.53 * cos(season) - 1.5 * sin(season); // minutes
  final solarHour = utc.hour + utc.minute / 60 + _longitude / 15 + clockError / 60;
  final hourAngle = _radians(15 * (solarHour - 12));
  final latitude = _radians(_latitude);
  final height = sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(hourAngle);
  return asin(height) * 180 / pi;
}

double _radians(double degrees) => degrees * pi / 180;
