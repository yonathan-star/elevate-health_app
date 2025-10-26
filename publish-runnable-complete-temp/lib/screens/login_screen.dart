import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'home_screen.dart';
import 'package:provider/provider.dart';
import '../providers/sugar_provider.dart';

enum EmailMode { login, signup }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailC = TextEditingController();
  final _passC = TextEditingController();

  EmailMode _mode = EmailMode.login; // default to login for clarity
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _emailC.dispose();
    _passC.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _err = null;
    });

    try {
      if (_mode == EmailMode.login) {
        final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailC.text.trim(),
          password: _passC.text.trim(),
        );
        // Make sure we have fresh state
        await cred.user?.reload();
        final u = FirebaseAuth.instance.currentUser;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Signed in. Verified: ${u?.emailVerified ?? false}')));
        }
        if (!(u?.emailVerified ?? false)) {
          await u?.sendEmailVerification();
          if (!mounted) return;
          await _showEmailVerifyDialog();
        }
        // If verified, navigate directly to Home to ensure the route stack is fresh.
        if (u?.emailVerified ?? false) {
          // Ensure our user doc exists with expected fields for other features
          await _ensureUserDoc(u);
          // Refresh provider state from server so charts/profile sync immediately
          try {
            context.read<SugarProvider>().loadData();
          } catch (_) {}
          if (!mounted) return;
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const HomeScreen()),
            (route) => false,
          );
          return;
        }
      } else {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailC.text.trim(),
          password: _passC.text.trim(),
        );
        try {
          await cred.user?.sendEmailVerification();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Verification email sent. Check your inbox.'),
              ),
            );
          }
        } catch (e) {
          // Surface send failures so we can diagnose missing emails
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to send verification email: $e')));
          }
        }
        if (!mounted) return;
        // ensure we have a user doc (it will be merged, safe before verification)
        await _ensureUserDoc(cred.user);
        try {
          // Load provider state where possible (no-op if not fully initialized yet)
          context.read<SugarProvider>().loadData();
        } catch (_) {}
        await _showEmailVerifyDialog();
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      final msg = e.message ?? e.code;
      setState(() => _err = msg);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sign-in failed: $msg')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _err = e.toString());
    } finally {
      // Always clear busy flag when the async work completes.
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ensureUserDoc(User? user) async {
    try {
      if (user == null) return;
      final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final snap = await ref.get();
      final data = snap.data() ?? {};
      final Map<String, dynamic> toWrite = {};
      // Only set defaults for missing fields so we don't overwrite existing lists
      if (data['email'] == null) toWrite['email'] = user.email;
      if (data['friends'] == null) toWrite['friends'] = <String>[];
      if (data['incoming_friend_requests'] == null) toWrite['incoming_friend_requests'] = <Map<String, dynamic>>[];
      if (data['created_at'] == null) toWrite['created_at'] = FieldValue.serverTimestamp();
      toWrite['updated_at'] = FieldValue.serverTimestamp();
      if (toWrite.isNotEmpty) {
        await ref.set(toWrite, SetOptions(merge: true));
      }
    } catch (_) {
      // ignore failures here; friend flows will surface permission issues separately
    }
  }

  Future<void> _showEmailVerifyDialog() async {
    if (!mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Verify your email'),
        content: const Text(
          'We sent a verification link to your email.\n\n'
          'Open it and tap “Verify”. Then return and tap “I’ve verified”.',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                // Try resend (requires a signed-in user). If not signed in, do a temp login.
                final current = FirebaseAuth.instance.currentUser;
                if (current != null) {
                  await current.sendEmailVerification();
                } else {
                  final email = _emailC.text.trim();
                  final pass = _passC.text.trim();
                  if (email.isNotEmpty && pass.isNotEmpty) {
                    final temp = await FirebaseAuth.instance
                        .signInWithEmailAndPassword(
                          email: email,
                          password: pass,
                        );
                    await temp.user?.sendEmailVerification();
                    await FirebaseAuth.instance.signOut();
                  }
                }
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Verification email re-sent')),
                );
              } catch (_) {
                /* ignore */
              }
            },
            child: const Text('Resend'),
          ),
          TextButton(
            onPressed: _handleIHaveVerified,
            child: const Text('I’ve verified'),
          ),
        ],
      ),
    );
  }

  /// Pressing "I've verified" should refresh the current user and close the dialog
  /// once emailVerified is true. If the current user is null or still stale,
  /// we do a quick sign-in+reload fallback using the entered credentials.
  Future<void> _handleIHaveVerified() async {
    try {
      // 1) If we have a current user, reload it
      await FirebaseAuth.instance.currentUser?.reload();
      var u = FirebaseAuth.instance.currentUser;

      // 2) If still not verified, try a quick sign-in+reload using entered creds
      if (!(u?.emailVerified ?? false)) {
        final email = _emailC.text.trim();
        final pass = _passC.text.trim();
        if (email.isNotEmpty && pass.isNotEmpty) {
          final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: email,
            password: pass,
          );
          await cred.user?.reload();
          u = FirebaseAuth.instance.currentUser;
        }
      }

      // 3) If verified now, close dialog. Stream in main.dart is userChanges()
      // so Home will appear without a full restart.
      if (u?.emailVerified ?? false) {
        if (!mounted) return;
        Navigator.of(context).pop(); // close dialog
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Still not verified — check your inbox'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not confirm verification: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFBFE8B2),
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ChoiceChip(
                          label: const Text('Sign up'),
                          selected: _mode == EmailMode.signup,
                          onSelected: (_) =>
                              setState(() => _mode = EmailMode.signup),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Log in'),
                          selected: _mode == EmailMode.login,
                          onSelected: (_) =>
                              setState(() => _mode = EmailMode.login),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _emailC,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Email',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passC,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_err != null)
                      Text(_err!, style: const TextStyle(color: Colors.red)),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2F5132),
                        ),
                        child: _busy
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                _mode == EmailMode.signup
                                    ? 'Sign up (email)'
                                    : 'Log in (email)',
                              ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'You must verify your email via the link we send before using the app.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                      textAlign: TextAlign.center,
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
