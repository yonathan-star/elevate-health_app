import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/sugar_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _limitController = TextEditingController();
  double _sliderValue = 25.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        final provider = context.read<SugarProvider>();
        final limit = provider.dailySugarLimit;
        _limitController.text = limit.toStringAsFixed(0);
        // Populate current limit into the UI controls
        _sliderValue = limit;
        _limitController.text = limit.toStringAsFixed(0);
        if (mounted) setState(() {});
      } catch (e) {
        // If provider isn't ready, skip initial fill — user can still edit and save later.
        debugPrint('SettingsScreen.initState: provider read failed: $e');
      }
    });
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Settings', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onBackground)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Daily Sugar Limit (grams)',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2F5132),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _limitController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Color(0xFF2F5132),
                          width: 2,
                        ),
                      ),
                    ),
                    onChanged: (v) {
                      final parsed = double.tryParse(v) ?? _sliderValue;
                      setState(() => _sliderValue = parsed.clamp(0.0, 500.0));
                    },
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 120,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${_sliderValue.toStringAsFixed(0)} g', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Slider(
              value: _sliderValue,
              min: 0,
              max: 500,
              divisions: 100,
              label: '${_sliderValue.toStringAsFixed(0)} g',
              onChanged: (v) => setState(() {
                _sliderValue = v;
                _limitController.text = v.toStringAsFixed(0);
              }),
              activeColor: const Color(0xFF2F5132),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final newLimit = double.tryParse(_limitController.text) ?? _sliderValue;
                  if (newLimit > 0) {
                    final provider = context.read<SugarProvider>();
                    await provider.updateDailySugarLimit(newLimit);
                    // Refresh provider from server to ensure consistent state across devices
                    try {
                      await provider.loadData();
                    } catch (_) {}
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Daily sugar limit updated!'),
                        backgroundColor: Color(0xFF6ABF69),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Please enter a valid sugar limit'),
                        backgroundColor: Color(0xFFF2A93B),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2F5132),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Save',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
