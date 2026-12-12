import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/game_config.dart';
import '../monitoring/error_reporter.dart';
import '../settings/settings_model.dart';

/// Storage keys used by [SaveService].
abstract final class _Keys {
  static const String currentLevel = 'current_level';
  static const String restartCountPrefix = 'restarts_';
  static const String removeAds = 'remove_ads';
  static const String gamesPlayed = 'games_played';
  static const String totalMoves = 'total_moves';
  static const String undosUsed = 'undos_used';
  static const String levelUndosPrefix = 'level_undos_';
  static const String starsMap = 'stars_map';
  static const String dailyCompleted = 'daily_completed_dates';
  static const String coins = 'coins';
  static const String loginLastClaim = 'login_last_claim';
  static const String loginDay = 'login_day';
  static const String chestsClaimed = 'chests_claimed';
  static const String dailyCoinsDates = 'daily_coins_dates';
  static const String savedGame = 'saved_game';
  static const String skillHistory = 'skill_history';
  static const String accountPrompts = 'account_prompt_levels';
  static const String ratePrompts = 'rate_prompt_levels';
  static const String rated = 'has_rated';

  // Settings
  static const String soundOn = 'setting_sound_on';
  static const String musicOn = 'setting_music_on';
  static const String vibrationOn = 'setting_vibration_on';
  static const String colorBlindMode = 'setting_color_blind';
  static const String mysteryLayers = 'setting_mystery_layers';
  static const String timedLevels = 'setting_timed_levels';
  static const String notifications = 'setting_notifications';
  static const String notificationsAsked = 'notifications_asked';
  static const String motiFedDay = 'moti_fed_day';
  static const String cratesOpened = 'crates_opened';
  static const String jarChoice = 'jar_choice';
  static const String motiFedStreak = 'moti_fed_streak';
  static const String motiAskedDay = 'moti_asked_day';
  static const String fastAnimations = 'setting_fast_animations';
}

/// Persists game progress, settings flags, and stats using [SharedPreferences].
///
/// Must not import `lib/game/`. Call [init] once at app start (and in test
/// setUp) before using any other method.
class SaveService {
  SaveService._();

  static SharedPreferences? _prefs;

  /// The initialised singleton. Throws if [init] has not been called.
  static SaveService get instance {
    assert(_prefs != null, 'SaveService.init() must be called first');
    return _singleton;
  }

  static final SaveService _singleton = SaveService._();

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  /// Initialises shared preferences. Safe to call multiple times (re-initialises
  /// the prefs instance, which allows test setUp to call it with mock values).
  static Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'local_save_init_failed');
      rethrow;
    }
  }

  static SharedPreferences get _p => _prefs!;

  /// Called after any saved value changes (used to schedule cloud backup).
  static void Function()? onChanged;

  static void _changed() => onChanged?.call();

  /// Every saved value, for cloud backup.
  Map<String, Object> exportSnapshot() => {
    for (final key in _p.getKeys())
      if (_p.get(key) case final Object value) key: value,
  };

  /// Replaces saved values with [snapshot] (after a cloud restore).
  Future<void> importSnapshot(Map<String, Object> snapshot) async {
    try {
      await _importSnapshotBody(snapshot);
      _changed();
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'local_save_import_failed');
      rethrow;
    }
  }

  Future<void> _importSnapshotBody(Map<String, Object> snapshot) async {
    for (final entry in snapshot.entries) {
      final v = entry.value;
      switch (v) {
        case final int i:
          await _p.setInt(entry.key, i);
        case final bool b:
          await _p.setBool(entry.key, b);
        case final double d:
          await _p.setDouble(entry.key, d);
        case final String str:
          await _p.setString(entry.key, str);
        case final List<String> list:
          await _p.setStringList(entry.key, list);
        case final List<dynamic> list:
          await _p.setStringList(entry.key, [for (final e in list) '$e']);
      }
    }
  }

  // ── Current level ──────────────────────────────────────────────────────────

  /// The 1-based id of the highest level the player has reached, capped at
  /// the last campaign level (finishing it stores one past the end).
  int get currentLevel =>
      (_p.getInt(_Keys.currentLevel) ?? 1).clamp(1, GameConfig.totalLevels);

  /// Whether every campaign level has been completed.
  bool get campaignComplete =>
      (_p.getInt(_Keys.currentLevel) ?? 1) > GameConfig.totalLevels;

  /// Advances [currentLevel] to [id] if [id] > current.
  Future<void> advanceLevel(int id) async {
    if (id > (_p.getInt(_Keys.currentLevel) ?? 1)) {
      await _p.setInt(_Keys.currentLevel, id);
      _changed();
    }
  }

  // ── Stars ──────────────────────────────────────────────────────────────────

  /// Stars earned for a level (0–3; 0 means not completed).
  int starsForLevel(int id) {
    final raw = _p.getString(_Keys.starsMap);
    if (raw == null) return 0;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return (map['$id'] as int?) ?? 0;
  }

  /// Updates stars for [id] only if [stars] > current value.
  Future<void> saveStars(int id, int stars) async {
    final raw = _p.getString(_Keys.starsMap);
    final map = raw != null
        ? (jsonDecode(raw) as Map<String, dynamic>)
        : <String, dynamic>{};
    final current = (map['$id'] as int?) ?? 0;
    if (stars > current) {
      map['$id'] = stars;
      await _p.setString(_Keys.starsMap, jsonEncode(map));
      _changed();
    }
  }

  // ── Restart count (for skip-level unlock) ──────────────────────────────────

  /// Number of restarts on [levelId] in the current play session.
  int restartCount(int levelId) =>
      _p.getInt('${_Keys.restartCountPrefix}$levelId') ?? 0;

  /// Increments the restart counter for [levelId].
  Future<void> incrementRestarts(int levelId) async {
    final key = '${_Keys.restartCountPrefix}$levelId';
    await _p.setInt(key, (_p.getInt(key) ?? 0) + 1);
    _changed();
  }

  /// Resets the restart counter when the player completes a level.
  Future<void> clearRestarts(int levelId) async {
    await _p.remove('${_Keys.restartCountPrefix}$levelId');
    _changed();
  }

  // ── Undo counters ──────────────────────────────────────────────────────────

  /// Total number of undos consumed across all games.
  int get totalUndosUsed => _p.getInt(_Keys.undosUsed) ?? 0;

  /// Increments the lifetime count of undos used.
  Future<void> recordUndoUsed() async {
    await _p.setInt(_Keys.undosUsed, totalUndosUsed + 1);
    _changed();
  }

  /// Remaining undos saved for a specific [levelId], if any.
  int? getSavedUndos(int levelId) =>
      _p.getInt('${_Keys.levelUndosPrefix}$levelId');

  /// Saves the remaining undos count for [levelId].
  Future<void> saveUndos(int levelId, int undosLeft) async {
    await _p.setInt('${_Keys.levelUndosPrefix}$levelId', undosLeft);
    _changed();
  }

  /// Clears saved undos when a level completes or restarts.
  Future<void> clearSavedUndos(int levelId) async {
    await _p.remove('${_Keys.levelUndosPrefix}$levelId');
    _changed();
  }

  // ── Skill history (adaptive difficulty) ───────────────────────────────────

  /// Recent level results as stored JSON (a list), or null.
  Object? loadSkillHistoryJson() {
    final raw = _p.getString(_Keys.skillHistory);
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  /// Stores recent level results ([json] must be JSON-encodable).
  Future<void> saveSkillHistoryJson(Object json) async {
    await _p.setString(_Keys.skillHistory, jsonEncode(json));
    _changed();
  }

  /// Levels after which the "save your progress" reminder was shown.
  Set<int> get accountPromptLevels => {
    for (final s in _p.getStringList(_Keys.accountPrompts) ?? const <String>[])
      ?int.tryParse(s),
  };

  /// Records that the reminder was shown after [level].
  Future<void> markAccountPrompt(int level) async {
    final list = {...accountPromptLevels, level}.map((e) => '$e').toList();
    await _p.setStringList(_Keys.accountPrompts, list);
  }

  /// Levels after which the "Enjoying Masala Pour?" card was shown.
  Set<int> get ratePromptLevels => {
    for (final s in _p.getStringList(_Keys.ratePrompts) ?? const <String>[])
      ?int.tryParse(s),
  };

  /// Records that the rating card was shown after [level].
  Future<void> markRatePrompt(int level) async {
    final list = {...ratePromptLevels, level}.map((e) => '$e').toList();
    await _p.setStringList(_Keys.ratePrompts, list);
  }

  /// Whether the player chose to rate the game (we then stop asking).
  bool get hasRated => _p.getBool(_Keys.rated) ?? false;

  /// Whether the notification permission prompt has been shown.
  bool get notificationsAsked => _p.getBool(_Keys.notificationsAsked) ?? false;

  /// Remembers that the notification prompt was shown.
  Future<void> setNotificationsAsked() =>
      _p.setBool(_Keys.notificationsAsked, true);

  Future<void> markRated() => _p.setBool(_Keys.rated, true);

  // ── In-progress level (resume) ─────────────────────────────────────────────

  /// The in-progress level snapshot (see `SavedGame`) for the campaign or
  /// the [daily] slot, or null. Local only: it changes on every move, so it
  /// is not part of the cloud backup.
  Map<String, Object?>? loadSavedGameJson({bool daily = false}) {
    final raw = _p.getString(_savedGameKey(daily));
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as Map).cast<String, Object?>();
    } catch (_) {
      return null;
    }
  }

  /// Stores the in-progress level snapshot in its slot.
  Future<void> saveGameJson(
    Map<String, Object?> json, {
    bool daily = false,
  }) async {
    await _p.setString(_savedGameKey(daily), jsonEncode(json));
    savedGameRevision.value++;
  }

  /// Forgets the in-progress level in the campaign or [daily] slot.
  Future<void> clearSavedGame({bool daily = false}) async {
    if (!_p.containsKey(_savedGameKey(daily))) return;
    await _p.remove(_savedGameKey(daily));
    savedGameRevision.value++;
  }

  /// Bumps whenever an in-progress level is saved or cleared (for the Home
  /// screen's "Continue" label).
  static final ValueNotifier<int> savedGameRevision = ValueNotifier(0);

  static String _savedGameKey(bool daily) =>
      daily ? '${_Keys.savedGame}_daily' : _Keys.savedGame;

  // ── Settings persistence ───────────────────────────────────────────────────

  /// Loads persisted user settings, falling back to [SettingsModel] defaults.
  SettingsModel loadSettings() {
    return SettingsModel(
      soundOn: _p.getBool(_Keys.soundOn) ?? true,
      musicOn: _p.getBool(_Keys.musicOn) ?? true,
      vibrationOn: _p.getBool(_Keys.vibrationOn) ?? true,
      colorBlindMode: _p.getBool(_Keys.colorBlindMode) ?? false,
      fastAnimations: _p.getBool(_Keys.fastAnimations) ?? false,
      mysteryLayers: _p.getBool(_Keys.mysteryLayers) ?? true,
      timedLevels: _p.getBool(_Keys.timedLevels) ?? true,
      notifications: _p.getBool(_Keys.notifications) ?? true,
    );
  }

  /// Persists [settings] to storage.
  Future<void> saveSettings(SettingsModel settings) async {
    await _p.setBool(_Keys.soundOn, settings.soundOn);
    _changed();
    await _p.setBool(_Keys.musicOn, settings.musicOn);
    _changed();
    await _p.setBool(_Keys.vibrationOn, settings.vibrationOn);
    _changed();
    await _p.setBool(_Keys.colorBlindMode, settings.colorBlindMode);
    _changed();
    await _p.setBool(_Keys.fastAnimations, settings.fastAnimations);
    _changed();
    await _p.setBool(_Keys.mysteryLayers, settings.mysteryLayers);
    await _p.setBool(_Keys.timedLevels, settings.timedLevels);
    await _p.setBool(_Keys.notifications, settings.notifications);
    _changed();
  }

  // ── Moti's daily feeding (cosmetic, no coins) ──────────────────────────────

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Whether Moti has had his treat today.
  bool motiFedToday([DateTime? now]) =>
      _p.getString(_Keys.motiFedDay) == _day(now ?? DateTime.now());

  /// Days in a row Moti has been fed (0 when a day was missed).
  int motiFedStreak([DateTime? now]) {
    final last = _p.getString(_Keys.motiFedDay);
    final today = now ?? DateTime.now();
    final yesterday = _day(today.subtract(const Duration(days: 1)));
    if (last != _day(today) && last != yesterday) return 0;
    return _p.getInt(_Keys.motiFedStreak) ?? 0;
  }

  /// Records today's feeding and returns the new streak.
  Future<int> feedMoti([DateTime? now]) async {
    final today = now ?? DateTime.now();
    if (motiFedToday(today)) return motiFedStreak(today);
    final streak = motiFedStreak(today) + 1;
    await _p.setString(_Keys.motiFedDay, _day(today));
    await _p.setInt(_Keys.motiFedStreak, streak);
    _changed();
    return streak;
  }

  /// Whether Moti already asked today (he asks once a day, never nags).
  bool motiAskedToday([DateTime? now]) =>
      _p.getString(_Keys.motiAskedDay) == _day(now ?? DateTime.now());

  Future<void> markMotiAsked([DateTime? now]) =>
      _p.setString(_Keys.motiAskedDay, _day(now ?? DateTime.now()));

  // ── Remove-ads flag ────────────────────────────────────────────────────────

  bool get adsRemoved => _p.getBool(_Keys.removeAds) ?? false;

  Future<void> setAdsRemoved() async {
    await _p.setBool(_Keys.removeAds, true);
    _changed();
  }

  // ── Stats ──────────────────────────────────────────────────────────────────

  int get gamesPlayed => _p.getInt(_Keys.gamesPlayed) ?? 0;
  int get totalMoves => _p.getInt(_Keys.totalMoves) ?? 0;

  Future<void> recordLevelComplete({required int moves}) async {
    await _p.setInt(_Keys.gamesPlayed, gamesPlayed + 1);
    _changed();
    await _p.setInt(_Keys.totalMoves, totalMoves + moves);
    _changed();
  }

  // ── Daily challenge ────────────────────────────────────────────────────────

  /// Completed daily date keys (YYYY-MM-DD).
  Set<String> get completedDailyDates {
    final raw = _p.getStringList(_Keys.dailyCompleted) ?? const [];
    return raw.toSet();
  }

  bool isDailyCompleted(String dateKey) =>
      completedDailyDates.contains(dateKey);

  Future<void> markDailyCompleted(String dateKey) async {
    final set = completedDailyDates..add(dateKey);
    await _p.setStringList(_Keys.dailyCompleted, set.toList()..sort());
    _changed();
  }

  // ── Coins & rewards ────────────────────────────────────────────────────────

  /// Current coin balance.
  int get coins => _p.getInt(_Keys.coins) ?? 0;

  /// Sets the coin balance (never below zero).
  Future<void> setCoins(int value) async {
    await _p.setInt(_Keys.coins, value < 0 ? 0 : value);
    _changed();
  }

  // ── Checked writes (Dadi's Kitchen) ───────────────────────────────────────

  /// The saved kitchen JSON, or null.
  String? get kitchenStateRaw => _p.getString('kitchen_state');

  /// Writes the coin balance and reports whether the phone accepted it.
  /// Unlike [setCoins], a failed write is reported instead of ignored.
  Future<bool> writeCoinsChecked(int value) async {
    final ok = await _p.setInt(_Keys.coins, value < 0 ? 0 : value);
    _changed();
    return ok;
  }

  /// Writes the kitchen JSON and reports whether the phone accepted it.
  Future<bool> writeKitchenChecked(String json) async {
    final ok = await _p.setString('kitchen_state', json);
    _changed();
    return ok;
  }

  /// Re-reads every value from the phone's storage, dropping anything that
  /// only reached memory (used to confirm kitchen writes really landed).
  Future<void> reloadFromDisk() => _p.reload();

  /// Date of the last claimed login reward, or null.
  DateTime? get loginLastClaim {
    final raw = _p.getString(_Keys.loginLastClaim);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  /// Streak day (1–7) of the last claimed login reward; 0 if never.
  int get loginDay => _p.getInt(_Keys.loginDay) ?? 0;

  /// Records a login reward claim for [date] as streak [day].
  Future<void> recordLoginClaim(DateTime date, int day) async {
    final d = DateTime(date.year, date.month, date.day);
    await _p.setString(_Keys.loginLastClaim, d.toIso8601String());
    _changed();
    await _p.setInt(_Keys.loginDay, day);
    _changed();
  }

  /// Campaign levels finished so far.
  int get levelsCompleted => ((_p.getInt(_Keys.currentLevel) ?? 1) - 1).clamp(
    0,
    GameConfig.totalLevels,
  );

  /// Levels whose milestone crate was opened.
  Set<int> get cratesOpened => {
    for (final s in _p.getStringList(_Keys.cratesOpened) ?? const <String>[])
      ?int.tryParse(s),
  };

  /// Records that the crate on [level] was opened.
  Future<void> markCrateOpened(int level) async {
    final set = cratesOpened..add(level);
    await _p.setStringList(_Keys.cratesOpened, [
      for (final c in set.toList()..sort()) '$c',
    ]);
    _changed();
  }

  /// The jar style the player picked (chapter-style index), or -1 to use
  /// each chapter's own jar.
  int get jarChoice => _p.getInt(_Keys.jarChoice) ?? -1;

  Future<void> setJarChoice(int index) async {
    await _p.setInt(_Keys.jarChoice, index);
    _changed();
  }

  /// Chapter indexes whose chest was already opened.
  Set<int> get chestsClaimed => {
    for (final s in _p.getStringList(_Keys.chestsClaimed) ?? const <String>[])
      int.parse(s),
  };

  /// Marks the chest of [chapterIndex] as opened.
  Future<void> markChestClaimed(int chapterIndex) async {
    final set = chestsClaimed..add(chapterIndex);
    await _p.setStringList(_Keys.chestsClaimed, [
      for (final c in set.toList()..sort()) '$c',
    ]);
    _changed();
  }

  /// Whether Daily Challenge coins were already paid for [dateKey].
  bool dailyCoinsPaid(String dateKey) =>
      (_p.getStringList(_Keys.dailyCoinsDates) ?? const []).contains(dateKey);

  /// Marks Daily Challenge coins as paid for [dateKey].
  Future<void> markDailyCoinsPaid(String dateKey) async {
    final list = [...?_p.getStringList(_Keys.dailyCoinsDates), dateKey];
    await _p.setStringList(_Keys.dailyCoinsDates, list);
    _changed();
  }
}
