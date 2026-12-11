import 'package:flame_audio/flame_audio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';

/// Audio filenames in `assets/audio/`.
abstract final class SoundFiles {
  static const String tap = 'tap.mp3';
  static const String click = 'click.mp3';
  static const String pour = 'pour_spice.wav';
  static const String error = 'error.mp3';
  static const String complete = 'complete.mp3';
  static const String win = 'win.mp3';
  static const String riser = 'riser.wav';
  static const String clink = 'clink.wav';

  static const List<String> allShortSounds = [
    tap,
    click,
    pour,
    error,
    complete,
    win,
    riser,
    clink,
  ];
}

/// Function signature for audio playback.
typedef AudioPlayerFn = Future<void> Function(String filename, {double volume});

/// Manages short sound effects and background music via [FlameAudio].
///
/// Respects user preferences in [SettingsModel]. Must not import `lib/game/`.
class SoundService {
  /// Creates the sound service. [playHandler] can be provided for unit testing.
  SoundService({
    this.soundEnabled = true,
    this.musicEnabled = true,
    AudioPlayerFn? playHandler,
  }) : _playHandler = playHandler ?? _defaultPlayHandler;

  /// Whether sound effects should play.
  final bool soundEnabled;

  /// Whether music should play.
  final bool musicEnabled;

  final AudioPlayerFn _playHandler;

  static bool _preloaded = false;

  /// Reusable players per sound. Creating a new native player for every tap
  /// and pour (what `FlameAudio.play` does) stalls slow Android phones
  /// mid-animation; pooled players are created once and replayed.
  static final Map<String, AudioPool> _pools = {};

  static Future<void> _defaultPlayHandler(
    String filename, {
    double volume = 1.0,
  }) async {
    final pool = _pools[filename];
    if (pool != null) {
      await pool.start(volume: volume);
    } else {
      await FlameAudio.play(filename, volume: volume);
    }
  }

  /// Preloads all short SFX files and creates their player pools.
  Future<void> preload() async {
    if (_preloaded) return;
    _preloaded = true;
    try {
      await FlameAudio.audioCache.loadAll(SoundFiles.allShortSounds);
      for (final file in SoundFiles.allShortSounds) {
        // Taps and pours can overlap, so keep a few players for them.
        final busy =
            file == SoundFiles.tap ||
            file == SoundFiles.pour ||
            file == SoundFiles.clink;
        _pools[file] = await FlameAudio.createPool(
          file,
          minPlayers: busy ? 2 : 1,
          maxPlayers: busy ? 4 : 2,
        );
      }
    } catch (_) {
      // Audio loading may fail in test environments or unsupported devices;
      // playback then falls back to one-off players.
    }
  }

  /// Plays a short audio clip if [soundEnabled] is true.
  Future<void> _play(String filename, {double volume = 1.0}) async {
    if (!soundEnabled) return;
    try {
      await _playHandler(filename, volume: volume);
    } catch (_) {
      // Audio playback failed or device is muted.
    }
  }

  /// Soft UI / jar select tap.
  Future<void> playTap() => _play(SoundFiles.tap, volume: 0.65);

  /// Stronger button click (menus / confirms).
  Future<void> playClick() => _play(SoundFiles.click, volume: 0.7);

  /// Spice pour flow.
  Future<void> playPour() => _play(SoundFiles.pour, volume: 0.85);

  /// Illegal move / error buzz.
  Future<void> playError() => _play(SoundFiles.error, volume: 0.75);

  /// Jar completed with one color.
  Future<void> playComplete() => _play(SoundFiles.complete, volume: 0.9);

  /// Level victory.
  Future<void> playWin() => _play(SoundFiles.win, volume: 1.0);

  /// Glass jar set down on the shelf at level start. Later jars play a
  /// little softer so a full shelf sounds like a row, not one loud hit.
  Future<void> playClink({int index = 0}) =>
      _play(SoundFiles.clink, volume: (0.55 - index * 0.04).clamp(0.25, 0.55));

  /// Rising drumroll under the final, level-winning pour.
  Future<void> playRiser() => _play(SoundFiles.riser, volume: 0.7);
}

/// Provides a [SoundService] instance synchronized with current user settings.
final soundServiceProvider = Provider<SoundService>((ref) {
  final settings = ref.watch(settingsControllerProvider);
  return SoundService(
    soundEnabled: settings.soundOn,
    musicEnabled: settings.musicOn,
  );
});
