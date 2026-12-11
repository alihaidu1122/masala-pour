import 'package:flutter/foundation.dart';

/// Immutable user preference values.
///
/// Must not import `lib/game/`.
@immutable
class SettingsModel {
  /// Creates settings with defaults or specified values.
  const SettingsModel({
    this.soundOn = true,
    this.musicOn = true,
    this.vibrationOn = true,
    this.colorBlindMode = false,
    this.fastAnimations = false,
    this.mysteryLayers = true,
    this.timedLevels = true,
    this.notifications = true,
  });

  /// Whether the game may send reminders and news notifications.
  final bool notifications;

  /// Whether some levels have a countdown clock. Off plays them untimed.
  final bool timedLevels;

  /// Whether some levels start with hidden "?" layers. Off plays every
  /// level with all colours showing.
  final bool mysteryLayers;

  /// Whether sound effects (SFX) are enabled.
  final bool soundOn;

  /// Whether background music is enabled.
  final bool musicOn;

  /// Whether haptic feedback vibration is enabled.
  final bool vibrationOn;

  /// Whether color-blind symbols are displayed on spice layers.
  final bool colorBlindMode;

  /// Whether animations run at accelerated speed (2x).
  final bool fastAnimations;

  /// Returns a copy of [SettingsModel] with the specified fields replaced.
  SettingsModel copyWith({
    bool? soundOn,
    bool? musicOn,
    bool? vibrationOn,
    bool? colorBlindMode,
    bool? fastAnimations,
    bool? mysteryLayers,
    bool? timedLevels,
    bool? notifications,
  }) {
    return SettingsModel(
      soundOn: soundOn ?? this.soundOn,
      musicOn: musicOn ?? this.musicOn,
      vibrationOn: vibrationOn ?? this.vibrationOn,
      colorBlindMode: colorBlindMode ?? this.colorBlindMode,
      fastAnimations: fastAnimations ?? this.fastAnimations,
      mysteryLayers: mysteryLayers ?? this.mysteryLayers,
      timedLevels: timedLevels ?? this.timedLevels,
      notifications: notifications ?? this.notifications,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SettingsModel &&
          runtimeType == other.runtimeType &&
          soundOn == other.soundOn &&
          musicOn == other.musicOn &&
          vibrationOn == other.vibrationOn &&
          colorBlindMode == other.colorBlindMode &&
          fastAnimations == other.fastAnimations &&
          mysteryLayers == other.mysteryLayers &&
          timedLevels == other.timedLevels &&
          notifications == other.notifications;

  @override
  int get hashCode => Object.hash(
    soundOn,
    musicOn,
    vibrationOn,
    colorBlindMode,
    fastAnimations,
    mysteryLayers,
    timedLevels,
    notifications,
  );

  @override
  String toString() =>
      'SettingsModel(sound: $soundOn, music: $musicOn, vib: $vibrationOn, '
      'colorBlind: $colorBlindMode, fastAnim: $fastAnimations, '
      'mystery: $mysteryLayers, timed: $timedLevels, '
      'notifications: $notifications)';
}
