import 'dart:math';

/// The Kaaba, in degrees (WGS 84). See docs/decisions/0012-qibla.md.
const kaaba = (lat: 21.42251, lng: 39.82619);

const _rad = pi / 180;

/// The direction to the Kaaba along the shortest way over the earth, in degrees clockwise from true north (0 to 360).
double qiblaFrom(double lat, double lng) {
  final a = lat * _rad, b = kaaba.lat * _rad, d = (kaaba.lng - lng) * _rad;
  final angle = atan2(sin(d), cos(a) * tan(b) - sin(a) * cos(d)) / _rad;
  return (angle + 360) % 360;
}

/// The distance to the Kaaba in kilometres, on a round earth.
double distanceToKaaba(double lat, double lng) {
  final a = lat * _rad, b = kaaba.lat * _rad, d = (kaaba.lng - lng) * _rad;
  final h = pow(sin((b - a) / 2), 2) + cos(a) * cos(b) * pow(sin(d / 2), 2);
  return 2 * 6371 * asin(min(1, sqrt(h)));
}

/// The shortest turn from one direction to another: -180 to 180, positive to the right.
double turnTo(double from, double to) => (to - from + 540) % 360 - 180;
