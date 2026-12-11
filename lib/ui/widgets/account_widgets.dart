import 'package:flutter/material.dart';

import '../../core/cloud/account_service.dart';

/// "Continue with Google" / "Continue with Apple" button in the providers'
/// usual black-and-white style.
class SignInButton extends StatelessWidget {
  /// Creates a button for [provider].
  const SignInButton({super.key, required this.provider, this.onPressed});

  final AccountProvider provider;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final apple = provider == AccountProvider.apple;
    final label = apple ? 'Continue with Apple' : 'Continue with Google';
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: apple ? Colors.black : Colors.white,
          foregroundColor: apple ? Colors.white : const Color(0xFF1F1F1F),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
          elevation: 2,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            apple
                ? const Icon(Icons.apple, size: 24)
                : const _GoogleG(size: 20),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// A simple four-colour "G" drawn in code (no image asset).
class _GoogleG extends StatelessWidget {
  const _GoogleG({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _GPainter()),
  );
}

class _GPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, s - stroke, s - stroke);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const deg = 3.14159265 / 180;
    canvas.drawArc(
      rect,
      -40 * deg,
      -100 * deg,
      false,
      p(const Color(0xFFEA4335)),
    );
    canvas.drawArc(
      rect,
      -140 * deg,
      -90 * deg,
      false,
      p(const Color(0xFFFBBC05)),
    );
    canvas.drawArc(
      rect,
      130 * deg,
      -90 * deg,
      false,
      p(const Color(0xFF34A853)),
    );
    canvas.drawArc(
      rect,
      40 * deg,
      -40 * deg,
      false,
      p(const Color(0xFF4285F4)),
    );
    canvas.drawLine(
      Offset(s / 2, s / 2),
      Offset(s - stroke / 2, s / 2),
      p(const Color(0xFF4285F4)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Settings card: shows the signed-in account, or the sign-in buttons.
class AccountCard extends StatefulWidget {
  /// Creates the card.
  const AccountCard({super.key});

  @override
  State<AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<AccountCard> {
  bool _busy = false;

  Future<void> _signIn(AccountProvider p) async {
    setState(() => _busy = true);
    final result = await AccountService.instance.signIn(p);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result != AccountResult.cancelled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AccountService.messageFor(result))),
      );
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    await AccountService.instance.signOut();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final account = AccountService.instance;
    return ValueListenableBuilder<int>(
      valueListenable: account.revision,
      builder: (context, _, _) {
        if (!account.isAvailable) {
          return const ListTile(
            leading: Icon(Icons.cloud_off_rounded),
            title: Text('Cloud save is not available on this device'),
          );
        }
        if (account.isSignedIn) {
          return Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.cloud_done_rounded,
                  color: Color(0xFF7DDB5B),
                ),
                title: const Text('Progress saved to your account'),
                subtitle: Text(
                  [
                    if (account.providerName != null) account.providerName!,
                    account.accountLabel ?? '',
                  ].where((e) => e.isNotEmpty).join(' · '),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.logout_rounded),
                title: const Text('Sign out'),
                subtitle: const Text('This phone keeps its progress'),
                onTap: _busy ? null : _signOut,
              ),
            ],
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sign in to keep your levels, stars and coins if you change '
                'phones or reinstall the game.',
              ),
              const SizedBox(height: 12),
              for (final p in account.providers) ...[
                SignInButton(
                  provider: p,
                  onPressed: _busy ? null : () => _signIn(p),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );
  }
}
