import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/rating/rating_service.dart';
import '../../core/storage/save_service.dart';
import '../../config/game_config.dart';
import '../../core/ads/ad_service.dart';
import '../../core/monitoring/error_reporter.dart';
import '../../core/settings/settings_controller.dart';
import '../widgets/account_widgets.dart';
import '../widgets/game_ui.dart';

/// User settings: audio, haptics, accessibility, animation speed, and privacy.
class SettingsScreen extends ConsumerWidget {
  /// Creates the settings screen.
  const SettingsScreen({super.key});

  static final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform()
      .catchError(
        (Object _) => PackageInfo(
          appName: GameConfig.appName,
          packageName: '',
          version: '',
          buildNumber: '',
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final notifier = ref.read(settingsControllerProvider.notifier);
    final theme = Theme.of(context);
    final consent = ref.read(adServiceProvider).consent;

    return GameBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Settings'),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _SectionHeader(title: 'Audio & Haptics', theme: theme),
            _SettingsCard(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_rounded),
                  title: const Text('Sound effects'),
                  value: settings.soundOn,
                  onChanged: notifier.setSound,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.spa_rounded),
                  title: const Text('Calm sounds'),
                  subtitle: const Text('Rain, birds and night ambience'),
                  value: settings.musicOn,
                  onChanged: notifier.setMusic,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.vibration_rounded),
                  title: const Text('Vibration'),
                  value: settings.vibrationOn,
                  onChanged: notifier.setVibration,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_rounded),
                  title: const Text('Notifications'),
                  subtitle: const Text('Daily reward reminders and news'),
                  value: settings.notifications,
                  onChanged: notifier.setNotifications,
                ),
              ],
            ),
            _SectionHeader(title: 'Gameplay & Accessibility', theme: theme),
            _SettingsCard(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.visibility_rounded),
                  title: const Text('Color-blind mode'),
                  value: settings.colorBlindMode,
                  onChanged: notifier.setColorBlind,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.help_center_rounded),
                  title: const Text('Mystery layers'),
                  subtitle: const Text(
                    'Hide some colours under "?" until they reach the top',
                  ),
                  value: settings.mysteryLayers,
                  onChanged: notifier.setMysteryLayers,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.timer_rounded),
                  title: const Text('Timed levels'),
                  subtitle: const Text(
                    'Some levels have a clock to beat. Turn off to play '
                    'them at your own pace',
                  ),
                  value: settings.timedLevels,
                  onChanged: notifier.setTimedLevels,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.speed_rounded),
                  title: const Text('Fast animations'),
                  value: settings.fastAnimations,
                  onChanged: notifier.setFastAnimations,
                ),
              ],
            ),
            _SectionHeader(title: 'Save your progress', theme: theme),
            const _SettingsCard(children: [AccountCard()]),
            _SectionHeader(title: 'About & Privacy', theme: theme),
            _SettingsCard(
              children: [
                ListTile(
                  leading: const Icon(Icons.star_rounded),
                  title: const Text('Rate Masala Pour'),
                  subtitle: const Text('Tell us what you think'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    SaveService.instance.markRated();
                    RatingService.instance.openStorePage();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy policy'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => _openUrl(context, GameConfig.privacyPolicyUrl),
                ),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms of service'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => _openUrl(context, GameConfig.termsOfServiceUrl),
                ),
                ListTile(
                  leading: const Icon(Icons.security_rounded),
                  title: const Text('Privacy options'),
                  subtitle: Text(
                    consent.isPrivacyOptionsRequired
                        ? 'Manage ad consent'
                        : 'Available when required by your region',
                  ),
                  trailing: consent.isPrivacyOptionsRequired
                      ? const Icon(Icons.chevron_right_rounded)
                      : null,
                  enabled: consent.isPrivacyOptionsRequired,
                  onTap: () async {
                    await consent.showPrivacyOptions();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('App version'),
                  subtitle: FutureBuilder<PackageInfo>(
                    future: _packageInfo,
                    builder: (context, snap) {
                      final info = snap.data;
                      final version = info == null || info.version.isEmpty
                          ? ''
                          : '${info.version} (${info.buildNumber}) · ';
                      return Text('$version${GameConfig.appName}');
                    },
                  ),
                ),
              ],
            ),
            if (kDebugMode) ...[
              _SectionHeader(title: 'Debug', theme: theme),
              _SettingsCard(
                children: [
                  ListTile(
                    leading: const Icon(Icons.bug_report_rounded),
                    title: const Text('Test Crashlytics crash'),
                    subtitle: const Text('Debug only — force a fatal crash'),
                    onTap: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Force crash?'),
                          content: const Text(
                            'This closes the app so Crashlytics can upload a '
                            'test report. Use a real device / simulator build.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Crash'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) await ErrorReporter.testCrash();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.warning_amber_rounded),
                    title: const Text('Test non-fatal error'),
                    onTap: () {
                      ErrorReporter.recordNonFatal(
                        Exception('debug_non_fatal_test'),
                        StackTrace.current,
                        reason: 'debug_non_fatal_test',
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Non-fatal test logged')),
                      );
                    },
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    var ok = false;
    try {
      ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // No browser / platform channel failure: fall through to the message.
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the page. Please try again later.'),
        ),
      );
    }
  }
}

/// Rounded translucent panel grouping one settings section, matching the
/// in-game HUD panels.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x66210B38),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.theme});

  final String title;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
      child: Text(
        title.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}
