import 'package:flutter/widgets.dart';

import 'analytics_service.dart';

/// Logs Firebase screen_view when named routes change.
class AnalyticsNavigatorObserver extends NavigatorObserver {
  /// Creates an observer bound to [analytics].
  AnalyticsNavigatorObserver(this.analytics);

  final AnalyticsService analytics;

  void _track(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (name == null || name.isEmpty) return;
    analytics.setScreen(name);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _track(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _track(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _track(previousRoute);
  }
}
