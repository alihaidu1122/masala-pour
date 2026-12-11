/// Which reminders to schedule and when. Pure rules, no plugins, so they can
/// be tested.
///
/// Must not import `lib/game/`.
library;

/// One scheduled reminder.
class Reminder {
  /// Creates a reminder.
  const Reminder({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
  });

  /// Notification id (the same id replaces an older one).
  final int id;

  /// `daily` or `comeback`, for analytics.
  final String kind;

  /// Local time to show it.
  final DateTime at;

  final String title;
  final String body;
}

/// Plans the reminders from "now". Called every time the app opens or goes to
/// the background, so a player who keeps playing never sees them: each call
/// replaces the previous plan.
abstract final class ReminderPlan {
  /// Notification ids used by reminders (cancelled together).
  static const List<int> ids = [101, 102, 103];

  /// Evening hour reminders are shown at (local time).
  static const int hour = 19;

  static const _daily = [
    (
      '🎁 Your daily reward is ready',
      'Tap to collect today\'s coins and keep your streak going.',
    ),
    (
      '🌶️ Fresh spices just arrived',
      'Your daily coins are waiting. Pack a few jars today!',
    ),
    (
      '🫙 Time for a calm puzzle',
      'Your daily reward is ready. One level before bed?',
    ),
  ];

  static const _comeback = [
    (
      '🌶️ The spices miss you!',
      'Level {level} is waiting. Can you pack every jar?',
    ),
    (
      '🫙 Your spice shelf is waiting',
      'Jump back in: level {level} is ready to sort.',
    ),
    (
      '😌 Need a calm break?',
      'A relaxing spice puzzle is waiting on level {level}.',
    ),
  ];

  /// Reminders for a player on [level], planned from [now].
  static List<Reminder> build({required DateTime now, required int level}) {
    // Vary the wording from day to day.
    final day = now.difference(DateTime(2024)).inDays;
    (String, String) pick(List<(String, String)> list, int salt) =>
        list[(day + salt) % list.length];
    String fill(String s) => s.replaceAll('{level}', '$level');

    final daily = pick(_daily, 0);
    final back3 = pick(_comeback, 1);
    final back7 = pick(_comeback, 2);
    return [
      Reminder(
        id: ids[0],
        kind: 'daily',
        at: _at(now, 1),
        title: daily.$1,
        body: daily.$2,
      ),
      Reminder(
        id: ids[1],
        kind: 'comeback',
        at: _at(now, 3),
        title: back3.$1,
        body: fill(back3.$2),
      ),
      Reminder(
        id: ids[2],
        kind: 'comeback',
        at: _at(now, 7),
        title: back7.$1,
        body: fill(back7.$2),
      ),
    ];
  }

  /// [days] after [now], at [hour]:00 local time.
  static DateTime _at(DateTime now, int days) =>
      DateTime(now.year, now.month, now.day + days, hour);

  /// Whether to ask for notification permission now: once, after the player
  /// has finished a few levels (so they know the game first).
  static bool shouldAsk({required int level, required bool asked}) =>
      !asked && level > 3;
}
