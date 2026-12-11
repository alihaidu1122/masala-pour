import 'package:flutter/material.dart';

import '../../config/game_config.dart';

/// Shown only when the phone can't finish saving an interrupted change to
/// coins and Dadi's Kitchen (for example when storage is full). The game
/// does not start, and nothing touches the save, until [retry] succeeds.
class SaveRecoveryApp extends StatefulWidget {
  /// Creates the screen.
  const SaveRecoveryApp({
    super.key,
    required this.retry,
    required this.onRecovered,
  });

  /// Tries the recovery again; true on success.
  final Future<bool> Function() retry;

  /// Starts the game once recovery succeeded.
  final Future<void> Function() onRecovered;

  @override
  State<SaveRecoveryApp> createState() => _SaveRecoveryAppState();
}

class _SaveRecoveryAppState extends State<SaveRecoveryApp> {
  bool _busy = false;
  bool _failedAgain = false;

  Future<void> _tryAgain() async {
    setState(() => _busy = true);
    final ok = await widget.retry();
    if (ok) {
      await widget.onRecovered();
      return;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _failedAgain = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: GameConfig.bgDeep,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.sd_storage_rounded,
                    size: 56,
                    color: GameConfig.brandAccent,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    "Can't save progress",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: GameConfig.textLight,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _failedAgain
                        ? 'Still not working. Free up some storage space on '
                              'your phone, then try again. Your coins and '
                              'progress are safe.'
                        : 'Your phone could not finish saving your last '
                              'change. Your coins and progress are safe. '
                              'Please try again.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: GameConfig.textLight,
                      fontSize: 16,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _tryAgain,
                    style: FilledButton.styleFrom(
                      backgroundColor: GameConfig.brandAccent,
                      foregroundColor: const Color(0xFF3A1A00),
                      minimumSize: const Size(200, 52),
                    ),
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : const Text(
                            'Try again',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
