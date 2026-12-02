import 'package:flutter_test/flutter_test.dart';

import 'package:contextos_flutter/models/watch_sensor_readings.dart';

void main() {
  test('parses 8-bit and 16-bit heart-rate measurements', () {
    expect(parseHeartRateMeasurement([0x00, 72]), 72);
    expect(parseHeartRateMeasurement([0x01, 0x2c, 0x01]), 300);
  });

  test('parses pulse-oximeter SFLOAT values and rejects invalid readings', () {
    expect(parsePulseOximeterMeasurement([0x00, 98, 0]), 98.0);
    expect(parsePulseOximeterMeasurement([0x00, 0x62, 0xf0]), 9.8);
    expect(parsePulseOximeterMeasurement([0x00, 0]), isNull);
    expect(parsePulseOximeterMeasurement([0x00, 0xff, 0x07]), isNull);
  });

  test('rejects truncated Bluetooth measurements', () {
    expect(parseHeartRateMeasurement([0x01, 72]), isNull);
    expect(parsePulseOximeterMeasurement([0x00, 98]), isNull);
  });

  test('low heart-rate alerts trigger once until rate rises above 60 bpm', () {
    final tracker = LowHeartRateEpisodeTracker();

    expect(tracker.shouldTrigger(60), isTrue);
    expect(tracker.shouldTrigger(54), isFalse);
    expect(tracker.shouldTrigger(61), isFalse);
    expect(tracker.shouldTrigger(60), isTrue);
  });
}
