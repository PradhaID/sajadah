import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sajadah/prayer/qibla.dart';

/// The same direction found another way: with vectors on a round earth, split into north and east.
double byVectors(double lat, double lng) {
  const r = pi / 180;
  List<double> v(double a, double b) => [cos(a * r) * cos(b * r), cos(a * r) * sin(b * r), sin(a * r)];
  double dot(List<double> a, List<double> b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  final k = v(kaaba.lat, kaaba.lng);
  final north = [-sin(lat * r) * cos(lng * r), -sin(lat * r) * sin(lng * r), cos(lat * r)];
  final east = [-sin(lng * r), cos(lng * r), 0.0];
  return (atan2(dot(k, east), dot(k, north)) / r + 360) % 360;
}

void main() {
  test('qibla: agrees with a second calculation everywhere, and lies the right way from known cities', () {
    for (var lat = -85.0; lat <= 85; lat += 5) {
      for (var lng = -180.0; lng < 180; lng += 7) {
        expect(turnTo(qiblaFrom(lat, lng), byVectors(lat, lng)).abs(), lessThan(1e-6), reason: '$lat, $lng');
      }
    }
    expect(qiblaFrom(-6.1751, 106.8272), closeTo(295.1, .3)); // Jakarta: north-west
    expect(qiblaFrom(40.7128, -74.006), closeTo(58.5, .3)); // New York: north-east
    expect(qiblaFrom(51.5074, -.1278), closeTo(119, .3)); // London: south-east
    expect(qiblaFrom(kaaba.lat - 1, kaaba.lng), closeTo(0, 1e-9));
    expect(distanceToKaaba(-6.1751, 106.8272), closeTo(7920, 30));
  });

  test('turns take the short way round', () {
    expect(turnTo(350, 10), 20);
    expect(turnTo(10, 350), -20);
    expect(turnTo(90, 90), 0);
  });
}
