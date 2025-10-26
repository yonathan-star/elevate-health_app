// lib/screens/daily_progress_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';

import '../data/videos.dart';
import '../providers/sugar_provider.dart';

class DailyProgressScreen extends StatefulWidget {
  const DailyProgressScreen({super.key});

  @override
  State<DailyProgressScreen> createState() => _DailyProgressScreenState();
}

class _DailyProgressScreenState extends State<DailyProgressScreen> {
  final _formKey = GlobalKey<FormState>();

  // Fields
  final _nameC = TextEditingController();
  final _weightC = TextEditingController(); // “170 lb” or “77 kg”

  int _stress = 3;
  int _mood = 3;
  int _energy = 3;
  int _focus = 3;
  int _skin = 3;
  int _sleep = 3;
  int _cravings = 3;

  bool _saving = false;

  @override
  void dispose() {
    _nameC.dispose();
    _weightC.dispose();
    super.dispose();
  }

  int _dayIndexForToday() {
    // Day number since challengeStart, clamped to [0, 13]
    final days = DateTime.now().difference(challengeStart).inDays;
    return days.clamp(0, dailyVideos.length - 1);
  }

  int _dayIndexFromStreak() {
    // Map user's current streak to a video index.
    // Per product rule: streak of 1 -> Day 2 (index 1). Use currentStreak
    // directly as the index, clamped into valid integer range.
    try {
      final streak = context.read<SugarProvider>().currentStreak;
      final maxIdx = dailyVideos.length - 1;
      var idx = streak;
      if (idx < 0) idx = 0;
      if (idx > maxIdx) idx = maxIdx;
      return idx;
    } catch (_) {
      // If provider isn't available for any reason, fall back to calendar-based day
      return _dayIndexForToday();
    }
  }

  String _todayId() {
    final now = DateTime.now();
    final d = DateTime(now.year, now.month, now.day);
    return "${d.year.toString().padLeft(4, '0')}-"
           "${d.month.toString().padLeft(2, '0')}-"
           "${d.day.toString().padLeft(2, '0')}";
  }

  Future<void> _openTodaysVideo() async {
    final idx = _dayIndexFromStreak();
    final url = dailyVideos[idx];
    debugPrint('DailyProgress: opening video idx=$idx url=$url');
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't open the video")),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must be signed in.')),
      );
      return;
    }

    setState(() => _saving = true);

    // Log uid for diagnostics
    debugPrint('DailyProgress: current uid=$uid');
    try {
      final dateId = _todayId();
      final dayIndex = _dayIndexFromStreak();
      debugPrint('DailyProgress: saving dayIndex=$dayIndex url=${dailyVideos[dayIndex]} for $dateId');

      final data = {
        'full_name': _nameC.text.trim(),
        'weight_text': _weightC.text.trim(),
        'stress_1_5': _stress,
        'mood_1_5': _mood,
        'energy_1_5': _energy,
        'focus_1_5': _focus,
        'skin_1_5': _skin,
        'sleep_1_5': _sleep,
        'cravings_1_5': _cravings,
  'day_index': dayIndex,              // 0..13 (mapped from user streak)
  'video_url': dailyVideos[dayIndex],
        'created_at': FieldValue.serverTimestamp(),
      };

      // One document per calendar day
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('daily_reports')
          .doc(dateId)
          .set(data, SetOptions(merge: true));

      // Refresh the local provider state so charts and streaks reflect server data
      try {
        context.read<SugarProvider>().loadData();
      } catch (_) {}

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Progress saved for today!'),
          backgroundColor: Color(0xFF6ABF69),
        ),
      );
      Navigator.pop(context);
    } on FirebaseException catch (e) {
      debugPrint('DailyProgress: FirebaseException save failed: ${e.code} ${e.message}');
      if (!mounted) return;
      if (e.code == 'permission-denied' || e.code == 'PERMISSION_DENIED') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Save failed: permission denied. Check Firestore rules or ensure you are authenticated.'),
            action: SnackBarAction(
              label: 'Rules',
              onPressed: () {
                showDialog<void>(
                  context: context,
                  builder: (dctx) => AlertDialog(
                    title: const Text('Firestore rules hint'),
                    content: const SingleChildScrollView(
                      child: Text(
                        "Sample rule to allow users to write their own daily_reports:\n\nservice cloud.firestore {\n  match /databases/{database}/documents {\n    match /users/{userId}/daily_reports/{reportId} {\n      allow read, write: if request.auth != null && request.auth.uid == userId;\n    }\n  }\n}\n\nIf you control rules, deploy the snippet or relax rules for testing. Do NOT leave open rules in production.",
                      ),
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('Close')),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: ${e.message ?? e.code}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Use streak-based index for the shown/played challenge video so the
    // label and playback are consistent (fall back to calendar-based if
    // provider isn't available).
    final dayIndex = _dayIndexFromStreak();
    final displayDay = (dayIndex.clamp(0, dailyVideos.length - 1)) + 1;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Daily Progress', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onBackground)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ElevatedButton.icon(
              onPressed: _openTodaysVideo,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6ABF69),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.play_circle_fill, color: Colors.white),
              label: Text(
                "Watch Today’s Video (Day $displayDay of ${dailyVideos.length})",
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
            const SizedBox(height: 20),

            const Text('Progress Report',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),

            const SizedBox(height: 16),
            _LabeledField(
              label:
                  'What is your Full Name? (Not included in the study; admin only) *',
              child: TextFormField(
                controller: _nameC,
                decoration: _input('Full name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
            ),

            const SizedBox(height: 12),
            _LabeledField(
              label: 'What is your current weight (include unit)? *',
              helper: 'Example: 170 lb  •  77 kg',
              child: TextFormField(
                controller: _weightC,
                decoration: _input('e.g. 170 lb or 77 kg'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
            ),

            const SizedBox(height: 12),
            _ScaleField(
              label: 'How would you rate your stress level today?',
              left: 'Not stressed at all',
              right: 'Very stressed',
              value: _stress,
              onChanged: (v) => setState(() => _stress = v),
            ),

            const SizedBox(height: 12),
            _ScaleField(
              label: 'How would you rate your mood today?',
              left: 'Great mood / very happy',
              right: 'Very aggravated / unhappy',
              value: _mood,
              onChanged: (v) => setState(() => _mood = v),
            ),

            const SizedBox(height: 12),
            _ScaleField(
              label: 'How would you rate your energy levels today?',
              left: 'High energy',
              right: 'Low energy',
              value: _energy,
              onChanged: (v) => setState(() => _energy = v),
            ),

            const SizedBox(height: 12),
            _ScaleField(
              label: 'How would you rate your focus level today?',
              left: 'Able to focus for hours',
              right: 'Distracted very easily',
              value: _focus,
              onChanged: (v) => setState(() => _focus = v),
            ),

            const SizedBox(height: 12),
            _ScaleField(
              label: 'How would you rate your skin appearance today?',
              left: 'Clear, smooth, even-toned',
              right: 'Acne, redness, inflamed',
              value: _skin,
              onChanged: (v) => setState(() => _skin = v),
            ),

            const SizedBox(height: 12),
            _ScaleField(
              label: 'How would you rate your quality of sleep?',
              left: 'Great quality of sleep',
              right: 'Poor quality of sleep',
              value: _sleep,
              onChanged: (v) => setState(() => _sleep = v),
            ),

            const SizedBox(height: 12),
            _ScaleField(
              label: 'How would you rate your sugar cravings today?',
              left: 'Don’t crave sugar at all',
              right: 'Constant sugar cravings',
              value: _cravings,
              onChanged: (v) => setState(() => _cravings = v),
            ),

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2F5132),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Save today’s progress',
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _input(String hint) => InputDecoration(
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      );
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, this.helper, required this.child});
  final String label;
  final String? helper;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF2F5132))),
      if (helper != null)
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 6),
          child: Text(helper!, style: const TextStyle(color: Colors.black54)),
        ),
      child,
    ]);
  }
}

class _ScaleField extends StatelessWidget {
  const _ScaleField({
    required this.label,
    required this.left,
    required this.right,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String left;
  final String right;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return _LabeledField(
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Slider(
            value: value.toDouble(),
            min: 1,
            max: 5,
            divisions: 4,
            label: value.toString(),
            onChanged: (v) => onChanged(v.round()),
            activeColor: const Color(0xFF6ABF69),
            inactiveColor: const Color(0xFFE9F6E9),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(left, style: const TextStyle(fontSize: 12, color: Colors.black54))),
              Flexible(child: Text(right, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: Colors.black54))),
            ],
          ),
        ],
      ),
    );
  }
}
