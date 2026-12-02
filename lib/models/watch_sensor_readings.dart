import 'dart:math' as math;

int? parseHeartRateMeasurement(List<int> data) {
  if (data.length < 2) return null;
  final isUint16 = data[0] & 0x01 != 0;
  if (isUint16) {
    if (data.length < 3) return null;
    return (data[1] & 0xff) | ((data[2] & 0xff) << 8);
  }

  return data[1] & 0xff;
}

double? parsePulseOximeterMeasurement(List<int> data) {
  if (data.length < 3) return null;
  final raw = (data[1] & 0xff) | ((data[2] & 0xff) << 8);
  var mantissa = raw & 0x0fff;
  if ((mantissa & 0x0800) != 0) mantissa -= 0x1000;
  var exponent = (raw >> 12) & 0x0f;
  if ((exponent & 0x08) != 0) exponent -= 0x10;
  final value = mantissa * math.pow(10, exponent);
  if (!value.isFinite || value < 0 || value > 100) {
    return null;
  }
  return value.toDouble();
}

class LowHeartRateEpisodeTracker {
  bool _isLowEpisodeActive = false;

  void reset() {
    _isLowEpisodeActive = false;
  }

  bool shouldTrigger(int heartRateBpm) {
    if (heartRateBpm > 60) {
      _isLowEpisodeActive = false;
      return false;
    }
    if (_isLowEpisodeActive) return false;
    _isLowEpisodeActive = true;
    return true;
  }
}
