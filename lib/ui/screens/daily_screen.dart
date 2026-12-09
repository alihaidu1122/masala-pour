import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../config/asset_paths.dart';
import '../../config/game_config.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/rewards/reward_rules.dart';
import '../../core/storage/save_service.dart';
import '../../game/levels/daily_challenge.dart';
import '../widgets/asset_icon.dart';
import '../widgets/coin_widgets.dart';
import '../widgets/game_ui.dart';

/// Daily Challenge hub: streak flame, today's puzzle and the 7-day coin
/// ladder that grows with the streak.
class DailyScreen extends ConsumerWidget {
  /// Creates the daily challenge screen.
  const DailyScreen({super.key});

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// "Wednesday, 9 December".
  static String friendlyDate(DateTime d) =>
      '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateTime.now();
    final key = DailyChallenge.dateKey(today);
    final done = SaveService.instance.completedDailyDates;
    final completed = done.contains(key);
    final level = DailyChallenge.generate(date: today);
    final streak = DailyChallenge.streak(done, today);
    final todayDay = DailyChallenge.streakDayForToday(done, today);
    final coins = RewardRules.dailyCoinsForStreak(todayDay);

    return GameBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const OutlinedText('Daily Challenge', fontSize: 24),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            _StreakHero(streak: streak, completed: completed),
            const SizedBox(height: 6),
            Text(
              friendlyDate(today),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              completed
                  ? 'Done for today. A new puzzle unlocks at midnight.'
                  : 'One fresh puzzle, the same for every player today.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: GameConfig.textMuted, height: 1.3),
            ),
            const SizedBox(height: 18),
            CandyButton(
              label: completed ? 'Play again' : 'Play Daily',
              subtitle: completed ? 'No coins on replays' : 'Win +$coins coins',
              color: completed ? CandyColor.purple : CandyColor.orange,
              height: 70,
              fontSize: 26,
              icon: const AssetIcon(AssetPaths.play, size: 36),
              onPressed: () {
                ref.read(analyticsServiceProvider).dailyStart(key);
                Navigator.of(context).pushNamed(
                  AppRoutes.game,
                  arguments: {
                    'levelId': level.id,
                    'dailyKey': key,
                    'dailyLevel': level,
                  },
                );
              },
            ),
            const SizedBox(height: 26),
            const OutlinedText('Streak rewards', fontSize: 18),
            const SizedBox(height: 4),
            const Text(
              'Win the daily puzzle on days in a row and the coins grow. '
              'Miss a day and the ladder starts again.',
              style: TextStyle(color: GameConfig.textMuted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            _StreakLadder(
              // Position of today on the ladder, and whether it is won.
              today: ((todayDay - 1) % RewardRules.dailyStreakCoins.length) + 1,
              todayDone: completed,
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakHero extends StatelessWidget {
  const _StreakHero({required this.streak, required this.completed});
  final int streak;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final lit = streak > 0;
    final flame = SizedBox(
      width: 120,
      height: 120,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.local_fire_department_rounded,
            size: 120,
            color: lit ? const Color(0xFFFF9A2E) : const Color(0x55FFFFFF),
            shadows: lit
                ? const [Shadow(color: Color(0xAAFF6A00), blurRadius: 30)]
                : null,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 34),
            child: Icon(
              Icons.local_fire_department_rounded,
              size: 62,
              color: lit ? const Color(0xFFFFE066) : const Color(0x33FFFFFF),
            ),
          ),
          if (lit)
            Padding(
              padding: const EdgeInsets.only(top: 48),
              child: Text(
                '$streak',
                style: const TextStyle(
                  color: Color(0xFF8A2A00),
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      label: '$streak day streak',
      excludeSemantics: true,
      child: Column(
        children: [
          lit && !completed ? Pulsing(child: flame) : flame,
          OutlinedText(
            streak == 0
                ? 'Start a streak today!'
                : streak == 1
                ? '1 day streak'
                : '$streak day streak',
            fontSize: 22,
            color: lit ? const Color(0xFFFFC83D) : Colors.white,
          ),
        ],
      ),
    );
  }
}

/// Seven coin chests, one per streak day. Past days are ticked, today
/// glows, and day 7 is the big one.
class _StreakLadder extends StatelessWidget {
  const _StreakLadder({required this.today, required this.todayDone});

  /// Today's 1-based position on the ladder.
  final int today;
  final bool todayDone;

  @override
  Widget build(BuildContext context) {
    final rewards = RewardRules.dailyStreakCoins;
    return Row(
      children: [
        for (var i = 0; i < rewards.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.5),
              child: _LadderDay(
                day: i + 1,
                coins: rewards[i],
                state: i + 1 < today || (i + 1 == today && todayDone)
                    ? _DayState.won
                    : i + 1 == today
                    ? _DayState.today
                    : _DayState.ahead,
                big: i == rewards.length - 1,
              ),
            ),
          ),
      ],
    );
  }
}

enum _DayState { won, today, ahead }

class _LadderDay extends StatelessWidget {
  const _LadderDay({
    required this.day,
    required this.coins,
    required this.state,
    required this.big,
  });

  final int day;
  final int coins;
  final _DayState state;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final won = state == _DayState.won;
    final today = state == _DayState.today;
    final card = Container(
      height: big ? 96 : 86,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: won
              ? const [Color(0xFF4E8C2E), Color(0xFF2F5E1A)]
              : today
              ? const [Color(0xFFFFB443), Color(0xFFE8681F)]
              : big
              ? const [Color(0xFF7A3FB0), Color(0xFF4A2172)]
              : const [Color(0xFF3C2A5C), Color(0xFF2B1C45)],
        ),
        border: Border.all(
          color: today
              ? const Color(0xFFFFF0B3)
              : big
              ? const Color(0xFFFFC83D)
              : const Color(0x33FFFFFF),
          width: today || big ? 2 : 1,
        ),
        boxShadow: today
            ? const [BoxShadow(color: Color(0x88FF9A2E), blurRadius: 12)]
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Day $day',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          won
              ? const Icon(Icons.check_rounded, color: Colors.white, size: 26)
              : big
              ? const Icon(
                  Icons.inventory_2_rounded,
                  color: Color(0xFFFFC83D),
                  size: 26,
                )
              : const CoinIcon(size: 22),
          FittedBox(
            child: Text(
              '$coins',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      label:
          'Day $day, $coins coins, '
          '${won
              ? 'won'
              : today
              ? 'today'
              : 'ahead'}',
      excludeSemantics: true,
      child: today ? Pulsing(child: card) : card,
    );
  }
}

/// Marks daily complete after a win when [dailyKey] is set.
Future<void> recordDailyWinIfNeeded(WidgetRef ref, String? dailyKey) async {
  if (dailyKey == null) return;
  await SaveService.instance.markDailyCompleted(dailyKey);
  ref.read(analyticsServiceProvider).dailyComplete(dailyKey);
}
