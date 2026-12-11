import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/notifications/reminder_plan.dart';

void main() {
  final now = DateTime(2026, 12, 11, 9, 30);

  test('plans a daily reminder tomorrow and come-backs at 3 and 7 days', () {
    final plan = ReminderPlan.build(now: now, level: 42);
    expect(plan.map((r) => r.id), ReminderPlan.ids);
    expect(plan[0].kind, 'daily');
    expect(plan[0].at, DateTime(2026, 12, 12, ReminderPlan.hour));
    expect(plan[1].at, DateTime(2026, 12, 14, ReminderPlan.hour));
    expect(plan[2].at, DateTime(2026, 12, 18, ReminderPlan.hour));
    for (final r in plan) {
      expect(r.at.isAfter(now), isTrue);
      expect(r.title, isNotEmpty);
      expect(r.body, isNot(contains('{level}')));
    }
  });

  test('come-back reminders name the level the player is on', () {
    final plan = ReminderPlan.build(now: now, level: 42);
    expect(
      plan
          .where((r) => r.kind == 'comeback')
          .every((r) => r.body.contains('42')),
      isTrue,
    );
  });

  test('plans cross month and year ends', () {
    final plan = ReminderPlan.build(now: DateTime(2026, 12, 30, 23), level: 1);
    expect(plan[0].at, DateTime(2026, 12, 31, ReminderPlan.hour));
    expect(plan[2].at, DateTime(2027, 1, 6, ReminderPlan.hour));
  });

  test('wording changes from day to day', () {
    final titles = {
      for (var d = 0; d < 3; d++)
        ReminderPlan.build(now: now.add(Duration(days: d)), level: 5)[0].title,
    };
    expect(titles.length, greaterThan(1));
  });

  test('asks for permission once, after level 3', () {
    expect(ReminderPlan.shouldAsk(level: 1, asked: false), isFalse);
    expect(ReminderPlan.shouldAsk(level: 3, asked: false), isFalse);
    expect(ReminderPlan.shouldAsk(level: 4, asked: false), isTrue);
    expect(ReminderPlan.shouldAsk(level: 30, asked: true), isFalse);
  });
}
