import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// A simple, dedicated screen that:
/// - shows the signed-in email
/// - lets the user resend the verification email
/// - polls for verification every few seconds
/// - or verifies immediately when the user taps "I've verified"
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  Timer? _pollTimer;
  bool _sending = false;
  bool _checking = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    // Periodically check if the user verified via the email link.
    _pollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _checkVerified(),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkVerified() async {
    if (_checking) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    if (!mounted) return;
    // Capture NavigatorState synchronously before any awaits.
    final nav = Navigator.of(context);
    setState(() => _checking = true);
    try {
      await user.reload();
      final fresh = FirebaseAuth.instance.currentUser;
      if ((fresh?.emailVerified ?? false) && mounted) {
        // We’re verified — schedule a post-frame callback that will pop to
        // the root using the captured Navigator. This avoids using
        // BuildContext across async gaps.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) nav.popUntil((route) => route.isFirst);
        });
      }
    } catch (e) {
      // non-fatal
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _resendEmail() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (_sending) return;

    setState(() {
      _sending = true;
      _err = null;
    });
    try {
      await user.sendEmailVerification();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        const SnackBar(content: Text('Verification email re-sent')),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _err = e.message ?? e.code);
    } catch (e) {
      if (!mounted) return;
      setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _iveVerified() async {
    // Same logic as polling, but immediate on tap.
    // Capture messenger synchronously before awaiting so we don't use
    // the BuildContext after the await.
    final messenger = ScaffoldMessenger.of(context);
    await _checkVerified();
    if (mounted && _err != null) {
      // If there was an error during last resend, show it.
      messenger.showSnackBar(SnackBar(content: Text(_err!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '(your email)';

    return Scaffold(
      backgroundColor: const Color(0xFFBFE8B2),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Verify your email', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onBackground)),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.mark_email_unread,
                      color: Color(0xFF2F5132),
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'We sent a verification link to:',
                      style: TextStyle(color: Colors.grey[700]),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Open the link in your inbox to verify this email. '
                      'Once verified, return here. We’ll also check automatically.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),

                    if (_err != null) ...[
                      Text(_err!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 8),
                    ],

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _sending ? null : _resendEmail,
                            child: _sending
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Resend email'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: _iveVerified,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF2F5132),
                            ),
                            child: _checking
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('I’ve verified'),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () async {
                        // Optional: sign out & go back to login to change email
                        final nav = Navigator.of(context);
                        await FirebaseAuth.instance.signOut();
                        if (!mounted) return;
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) nav.popUntil((route) => route.isFirst);
                        });
                      },
                      child: const Text('Use a different email'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
