import 'package:just_audio/just_audio.dart';

/// Short, local feedback for the shared voice composer.
class ChatVoiceCues {
  _VoiceCue? _ready;
  _VoiceCue? _discard;
  Future<void>? _discardPlayback;

  void prepare() {
    _ready ??= _VoiceCue('record-ready');
    _discard ??= _VoiceCue('record-discard');
  }

  Future<void> beforeRecording(bool Function() isStillStarting) async {
    // A quick second hold can begin while the discard sound is finishing.
    await _discardPlayback;
    if (isStillStarting()) await _ready?.play();
  }

  void discarded() {
    _discardPlayback = _discard?.play();
  }

  Future<void> dispose() async {
    await Future.wait([?_ready?.dispose(), ?_discard?.dispose()]);
  }
}

class _VoiceCue {
  _VoiceCue(String asset) {
    _load(asset);
  }

  final _player = AudioPlayer(
    handleInterruptions: false,
    handleAudioSessionActivation: false,
    androidApplyAudioAttributes: false,
  );
  bool _loaded = false;

  Future<void> _load(String asset) async {
    try {
      await _player.setAsset('assets/v2/audio/$asset.wav');
      _loaded = true;
    } catch (_) {
      // Feedback is optional if the platform cannot load its audio.
    }
  }

  Future<void> play() async {
    if (!_loaded) return;
    try {
      await _player
          .seek(Duration.zero)
          .timeout(const Duration(milliseconds: 60));
      await _player.play().timeout(const Duration(milliseconds: 140));
    } catch (_) {
      // Slow audio startup should never hold up the microphone.
    } finally {
      try {
        await _player.pause();
      } catch (_) {
        // The chat can close while a cue is playing.
      }
    }
  }

  Future<void> dispose() async {
    _loaded = false;
    await _player.dispose();
  }
}
