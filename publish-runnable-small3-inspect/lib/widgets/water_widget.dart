import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WaterWidget extends StatefulWidget {
  final double goalOz;
  const WaterWidget({super.key, this.goalOz = 64});

  @override
  State<WaterWidget> createState() => _WaterWidgetState();
}

class _WaterWidgetState extends State<WaterWidget> {
  // store incremental events (oz) so we can undo reliably
  List<double> _events = [];

  String _keyForToday() {
    final d = DateTime.now();
    return 'water_events_${d.year}_${d.month}_${d.day}';
  }

  double get _todayOz => _events.fold(0.0, (s, e) => s + e);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_keyForToday()) ?? [];
    setState(() => _events = list.map((s) => double.tryParse(s) ?? 0.0).where((v) => v != 0.0).toList());
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyForToday(), _events.map((e) => e.toString()).toList());
  }

  void _addAmountOz(double oz) {
    setState(() {
      _events.add(oz);
    });
    _save();
  }

  void _addAmountMl(double ml) => _addAmountOz(ml * 0.033814);

  void _undo() {
    if (_events.isEmpty) return;
    setState(() => _events.removeLast());
    _save();
  }

  void _reset() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset water intake?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reset')),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _events = []);
    _save();
  }

  Future<void> _showCustomAddDialog() async {
    final controller = TextEditingController();
    var unit = 'oz';
    final res = await showDialog<bool?>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
        return AlertDialog(
          title: const Text('Add water'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Radio<String>(value: 'oz', groupValue: unit, onChanged: (v) => setState(() => unit = v ?? 'oz')),
                  const Text('oz'),
                  const SizedBox(width: 12),
                  Radio<String>(value: 'ml', groupValue: unit, onChanged: (v) => setState(() => unit = v ?? 'ml')),
                  const Text('ml'),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        );
      }),
    );
    if (res != true) return;
    final v = double.tryParse(controller.text.trim());
    if (v == null || v <= 0) return;
    if (unit == 'oz') _addAmountOz(v); else _addAmountMl(v);
  }

  String _fmtOz(double v) => '${v.toStringAsFixed(0)} fl oz';
  String _fmtMl(double v) => '${(v / 0.033814).round()} ml';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = _todayOz;
    final goal = widget.goalOz;
    final progress = goal > 0 ? (current / goal) : 0.0;
    final progressClamped = progress.clamp(0.0, 1.0);

    final colorScheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Water', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Text('Goal: ${goal.toStringAsFixed(0)} fl oz', style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_fmtOz(current), style: theme.textTheme.headlineSmall?.copyWith(color: colorScheme.onSurface)),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: progressClamped,
                      minHeight: 10,
                      color: theme.colorScheme.primary,
                      backgroundColor: theme.brightness == Brightness.dark ? Colors.grey[800] : Colors.grey[200],
                    ),
                    const SizedBox(height: 6),
                    Text(progress >= 1.0 ? 'Reached ${ (progress * 100).round()}% of goal' : '${(progress * 100).round()}% of goal', style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurface)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (progress > 1.0)
                Chip(label: Text('+${(current - goal).toStringAsFixed(0)} oz'), backgroundColor: theme.colorScheme.secondary.withOpacity(0.12)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton(onPressed: () => _addAmountOz(8), child: const Text('+8 oz')),
              ElevatedButton(onPressed: () => _addAmountOz(16), child: const Text('+16 oz')),
              ElevatedButton(onPressed: () => _addAmountMl(250), child: const Text('+250 ml')),
              ElevatedButton(onPressed: () => _addAmountMl(500), child: const Text('+500 ml')),
              OutlinedButton(onPressed: _showCustomAddDialog, child: const Text('Custom')),
              TextButton(onPressed: _undo, child: const Text('Undo')),
              TextButton(onPressed: _reset, child: const Text('Reset')),
            ],
          ),
        ],
      ),
    );
  }
}
