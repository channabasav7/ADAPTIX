import 'dart:async';
import 'dart:typed_data';

class VadConfig {
  const VadConfig();
}

sealed class VadEvent {
  const VadEvent();
}

class VadSpeechEnd extends VadEvent {
  const VadSpeechEnd();
}

class VadMisfire extends VadEvent {
  const VadMisfire();
}

class VadFrameProcessed extends VadEvent {
  const VadFrameProcessed({required this.audioData});

  final Float32List audioData;
}

class VadRealSpeechStart extends VadEvent {
  const VadRealSpeechStart();
}

class VadError extends VadEvent {
  const VadError({required this.message});

  final String message;
}

class VadPlus {
  final StreamController<VadEvent> _events =
      StreamController<VadEvent>.broadcast();

  Stream<VadEvent> get events => _events.stream;

  Future<void> initialize({VadConfig config = const VadConfig()}) async {}

  Future<void> start() async {}

  void stop() {}

  void dispose() {
    unawaited(_events.close());
  }
}
