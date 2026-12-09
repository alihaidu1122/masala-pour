import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

import '../../config/game_config.dart';

/// Ambient sound files in `assets/audio/ambience/`.
abstract final class AmbienceFiles {
  /// Rain in a rainforest with birds and rolling thunder (seamless loop).
  /// "Rain Sound And Rainforest" from Chosic, CC0 (public domain).
  static const String monsoon = 'ambience/monsoon_loop.m4a';

  /// Morning birdsong (loop).
  static const String birds = 'ambience/birds_loop.mp3';

  /// Crickets at night (loop).
  static const String night = 'ambience/night_loop.wav';

  /// Seconds into [monsoon] where the sky should glow: about a second
  /// before each thunder roll in the recording (light arrives first).
  static const List<double> monsoonFlashes = [
    4.2, 68.0, 78.0, 121.5, 141.0, 146.5, 185.2, 209.0, 214.5, //
  ];

  /// Playback loudness per file (recordings differ in level).
  static double volumeFor(String file) => file == monsoon ? 0.6 : 0.32;

  /// The looping bed for each scene.
  static String loopFor(CalmMood mood) => switch (mood) {
    CalmMood.monsoon => monsoon,
    CalmMood.garden => birds,
    CalmMood.night => night,
  };
}

/// Quiet background sound (rain, birds, crickets) that matches the calm scene
/// behind the jars.
///
/// - One looping player, faded in and out so it never starts abruptly.
/// - Mixes with the player's own music instead of stopping it.
/// - Paused while the app is in the background or a video ad is playing.
/// - A missing sound file is skipped quietly.
class AmbienceService {
  AmbienceService._();

  /// Shared instance.
  static final AmbienceService instance = AmbienceService._();

  /// How much quieter the bed gets once a level is solved.
  static const double solvedFactor = 0.45;

  static final AudioContext _mix = AudioContextConfig(
    focus: AudioContextConfigFocus.mixWithOthers,
  ).build();

  AudioPlayer? _player;
  String? _file;
  bool _enabled = true;
  bool _wanted = false; // a game screen asked for sound
  Object? _owner;
  int _holds = 0; // ads / background
  Timer? _fade;
  Completer<void>? _fadeDone;
  Timer? _cueTimer;
  Duration _lastPos = Duration.zero;
  bool _softened = false;

  /// Called when the recording's thunder is about to roll, so the scene can
  /// glow in the sky first. Only fires while the monsoon sound is playing.
  void Function()? onSkyFlash;

  /// Whether the monsoon recording is playing and driving the sky glow.
  bool get drivesSkyFlash =>
      _shouldPlay && _player != null && _file == AmbienceFiles.monsoon;

  /// Whether ambience may play at all (the "Calm sounds" setting).
  bool get enabled => _enabled;

  /// Turns ambience on or off (from Settings).
  void setEnabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    unawaited(_apply());
  }

  /// Starts the looping sound for [mood] (a game screen opened).
  ///
  /// [owner] is the screen asking; when the next level's screen opens before
  /// the old one closes, the old screen's [stop] is then ignored.
  Future<void> play(CalmMood mood, {required Object owner}) async {
    _owner = owner;
    _wanted = true;
    _softened = false;
    final file = AmbienceFiles.loopFor(mood);
    if (file != _file) {
      await _stopPlayer();
      _file = file;
    }
    await _apply();
  }

  /// Fades out and stops (the game screen closed).
  Future<void> stop({required Object owner}) async {
    if (!identical(owner, _owner)) return;
    _owner = null;
    _wanted = false;
    await _stopPlayer();
  }

  /// Pauses for a while (an ad is showing, or the app went to the background).
  /// Every [hold] must be matched by a [release].
  void hold() {
    _holds++;
    unawaited(_apply());
  }

  /// Ends a [hold].
  void release() {
    if (_holds > 0) _holds--;
    unawaited(_apply());
  }

  /// The level is solved: the rain eases off (sound gets softer).
  void soften() {
    if (_softened) return;
    _softened = true;
    unawaited(_apply());
  }

  double get _targetVolume {
    final file = _file;
    if (file == null) return 0;
    return AmbienceFiles.volumeFor(file) * (_softened ? solvedFactor : 1);
  }

  /// Whether playback moving from [last] to [now] seconds passed a cue.
  /// Handles the jump back to the start of the loop; a big forward jump
  /// (stale position after a pause) counts as no cue.
  @visibleForTesting
  static bool cuePassed(double last, double now, List<double> cues) {
    final wrapped = now < last;
    if (!wrapped && now - last > 5) return false;
    return cues.any(
      (cue) =>
          wrapped ? (cue > last || cue <= now) : (cue > last && cue <= now),
    );
  }

  /// Watches playback and fires [onSkyFlash] as each cue time passes
  /// (also across the jump back to the start of the loop).
  void _watchCues() {
    _cueTimer?.cancel();
    if (_file != AmbienceFiles.monsoon) return;
    _cueTimer = Timer.periodic(const Duration(milliseconds: 400), (_) async {
      final p = _player;
      if (p == null || !_shouldPlay || _softened) return;
      final Duration? pos;
      try {
        pos = await p.getCurrentPosition();
      } catch (_) {
        return;
      }
      if (pos == null) return;
      final last = _lastPos.inMilliseconds / 1000;
      final now = pos.inMilliseconds / 1000;
      _lastPos = pos;
      if (cuePassed(last, now, AmbienceFiles.monsoonFlashes)) {
        onSkyFlash?.call();
      }
    });
  }

  bool get _shouldPlay => _enabled && _wanted && _holds == 0;

  Future<void> _apply() async {
    if (_shouldPlay) {
      await _startPlayer();
    } else if (_player != null) {
      await _fadeTo(0, pauseAfter: true);
    }
  }

  Future<void> _startPlayer() async {
    final file = _file;
    if (file == null) return;
    try {
      var player = _player;
      if (player == null) {
        player = AudioPlayer()..audioCache = FlameAudio.audioCache;
        _player = player;
        await player.setAudioContext(_mix);
        await player.setReleaseMode(ReleaseMode.loop);
        await player.setVolume(0);
        await player.setSource(AssetSource(file));
      }
      if (player.state != PlayerState.playing) {
        await player.resume();
        _lastPos = await player.getCurrentPosition() ?? Duration.zero;
        _watchCues();
      }
      await _fadeTo(_targetVolume);
    } catch (e) {
      // Sound file not added yet, or audio unavailable: stay silent.
      debugPrint('Ambience skipped ($file): $e');
      final p = _player;
      _player = null;
      unawaited(p?.dispose());
    }
  }

  Future<void> _stopPlayer() async {
    final p = _player;
    if (p == null) return;
    _cueTimer?.cancel();
    await _fadeTo(0);
    _player = null;
    try {
      await p.stop();
      await p.dispose();
    } catch (_) {}
  }

  /// Fades the volume over about a second.
  Future<void> _fadeTo(double target, {bool pauseAfter = false}) {
    final p = _player;
    if (p == null) return Future.value();
    // A newer fade replaces an older one; let anyone awaiting it go on.
    _fade?.cancel();
    final old = _fadeDone;
    if (old != null && !old.isCompleted) old.complete();
    final done = Completer<void>();
    _fadeDone = done;
    final start = p.volume;
    const steps = 12;
    var i = 0;
    _fade = Timer.periodic(const Duration(milliseconds: 80), (t) async {
      i++;
      final v = start + (target - start) * (i / steps);
      try {
        await p.setVolume(v.clamp(0.0, 1.0));
      } catch (_) {}
      if (i >= steps) {
        t.cancel();
        if (pauseAfter && target == 0) {
          try {
            await p.pause();
          } catch (_) {}
        }
        if (!done.isCompleted) done.complete();
      }
    });
    return done.future;
  }
}
