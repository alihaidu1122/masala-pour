import 'dart:math';

import 'package:flutter/material.dart';

import 'coin_widgets.dart';

/// Coins that fly one by one from a reward on screen into a coin counter
/// pinned to the top-left corner, ticking the counter up as each lands.
///
/// Shown above dialogs through the root [Overlay]; call [dispose] when the
/// dialog closes.
class CoinFlight {
  CoinFlight._(this._entry, this._state);

  final OverlayEntry _entry;
  final ValueNotifier<_FlightState> _state;
  bool _disposed = false;

  /// Inserts the counter showing [balance]. Nothing flies until [fly].
  static CoinFlight show(
    BuildContext context, {
    required int balance,
    VoidCallback? onTick,
  }) {
    final state = ValueNotifier(_FlightState(balance));
    final entry = OverlayEntry(
      builder: (_) => Material(
        type: MaterialType.transparency,
        child: _CoinFlightLayer(state: state, onTick: onTick),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(entry);
    return CoinFlight._(entry, state);
  }

  /// Sends [amount] coins from the widget under [from] to the counter.
  void fly(GlobalKey from, int amount) {
    if (_disposed || amount <= 0) return;
    final box = from.currentContext?.findRenderObject() as RenderBox?;
    final Offset origin;
    if (box != null && box.attached) {
      origin = box.localToGlobal(box.size.center(Offset.zero));
    } else {
      // Fall back to the middle of the screen.
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      final size = view.physicalSize / view.devicePixelRatio;
      origin = size.center(Offset.zero);
    }
    _state.value = _state.value.launch(origin, amount);
  }

  /// Removes the counter and any coins still in the air.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _entry.remove();
    _entry.dispose();
    _state.dispose();
  }
}

class _Batch {
  _Batch(this.id, this.origin, this.amount);
  final int id;
  final Offset origin;
  final int amount;
}

class _FlightState {
  const _FlightState(this.balance, [this.batches = const [], this.nextId = 0]);
  final int balance; // coins already counted
  final List<_Batch> batches;
  final int nextId;

  _FlightState launch(Offset origin, int amount) => _FlightState(balance, [
    ...batches,
    _Batch(nextId, origin, amount),
  ], nextId + 1);
}

class _CoinFlightLayer extends StatefulWidget {
  const _CoinFlightLayer({required this.state, this.onTick});
  final ValueNotifier<_FlightState> state;
  final VoidCallback? onTick;

  @override
  State<_CoinFlightLayer> createState() => _CoinFlightLayerState();
}

class _CoinFlightLayerState extends State<_CoinFlightLayer>
    with TickerProviderStateMixin {
  final _counterKey = GlobalKey();
  final _shown = <int, int>{}; // batch id -> coins counted so far
  final _controllers = <int, AnimationController>{};
  int _counted = 0;
  late final AnimationController _bump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
  );

  @override
  void initState() {
    super.initState();
    _counted = widget.state.value.balance;
    widget.state.addListener(_onState);
  }

  void _onState() {
    final s = widget.state.value;
    for (final b in s.batches) {
      if (_controllers.containsKey(b.id)) continue;
      final c = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 650 + _icons(b.amount) * 70),
      );
      _controllers[b.id] = c;
      _shown[b.id] = 0;
      c.addListener(() => _progress(b, c.value));
      c.forward();
    }
    setState(() {});
  }

  /// Coin icons for a batch: one per coin up to 12.
  static int _icons(int amount) => min(amount, 12);

  void _progress(_Batch b, double t) {
    final n = _icons(b.amount);
    var landed = 0;
    for (var i = 0; i < n; i++) {
      if (_coinT(t, i, n) >= 1) landed++;
    }
    final before = _shown[b.id]!;
    if (landed > before) {
      // Spread the batch's coins over its icons; the last icon rounds up.
      final value = landed == n ? b.amount : (b.amount * landed / n).floor();
      final prev = before == n ? b.amount : (b.amount * before / n).floor();
      _shown[b.id] = landed;
      setState(() => _counted += value - prev);
      _bump.forward(from: 0);
      widget.onTick?.call();
    }
  }

  /// 0..1 travel of coin [i] of [n] at batch time [t].
  static double _coinT(double t, int i, int n) {
    final start = n <= 1 ? 0.0 : 0.45 * i / (n - 1);
    return ((t - start) / 0.55).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    for (final c in _controllers.values) {
      c.dispose();
    }
    _bump.dispose();
    super.dispose();
  }

  Offset? _target() {
    final box = _counterKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    return box.localToGlobal(Offset(box.size.height / 2, box.size.height / 2));
  }

  @override
  Widget build(BuildContext context) {
    final target = _target();
    final coins = <Widget>[];
    if (target != null) {
      for (final b in widget.state.value.batches) {
        final c = _controllers[b.id];
        if (c == null || c.isCompleted) continue;
        final n = _icons(b.amount);
        final rnd = Random(b.id * 31 + 7);
        for (var i = 0; i < n; i++) {
          final spread = Offset(
            rnd.nextDouble() * 60 - 30,
            rnd.nextDouble() * 30 - 15,
          );
          coins.add(
            AnimatedBuilder(
              animation: c,
              builder: (_, _) {
                final t = _coinT(c.value, i, n);
                if (t <= 0 || t >= 1) return const SizedBox.shrink();
                final e = Curves.easeInCubic.transform(t);
                final from = b.origin + spread;
                // Arc up and over towards the counter.
                final ctrl = Offset(
                  (from.dx + target.dx) / 2 + 60,
                  min(from.dy, target.dy) - 80,
                );
                final p =
                    from * pow(1 - e, 2).toDouble() +
                    ctrl * (2 * (1 - e) * e) +
                    target * (e * e);
                return Positioned(
                  left: p.dx - 13,
                  top: p.dy - 13,
                  child: Transform.scale(
                    scale: 1.15 - 0.35 * e,
                    child: const CoinIcon(size: 26),
                  ),
                );
              },
            ),
          );
        }
      }
    } else {
      // Lay out the counter first, then start drawing coins.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }

    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            left: 16,
            top: MediaQuery.paddingOf(context).top + 10,
            child: AnimatedBuilder(
              animation: _bump,
              builder: (_, child) => Transform.scale(
                scale: 1 + 0.12 * sin(_bump.value * pi),
                alignment: Alignment.centerLeft,
                child: child,
              ),
              child: KeyedSubtree(
                key: _counterKey,
                child: CoinPill(amount: _counted),
              ),
            ),
          ),
          ...coins,
        ],
      ),
    );
  }
}
