import 'package:flutter/material.dart';
// Search screen should only return the selected item. Persistence is handled by the caller.
import 'package:elevate_health_app/services/barcode_lookup_service.dart';

class FoodSearchScreen extends StatefulWidget {
  const FoodSearchScreen({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  State<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends State<FoodSearchScreen> {
  final _qController = TextEditingController();
  bool _loading = false;
  List<Map<String, dynamic>> _results = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null) {
      _qController.text = widget.initialQuery!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _search());
    }
  }

  @override
  void dispose() {
    _qController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _qController.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _loading = true;
      _results = [];
    });
    try {
      final res = await BarcodeLookupService.searchFoods(q, number: 8);
      setState(() => _results = res);
    } catch (_) {
      setState(() => _results = []);
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Search Food', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onBackground)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qController,
                    decoration: const InputDecoration(
                      labelText: 'Search food name',
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _search,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2F5132),
                  ),
                  child: const Text('Search'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading) const LinearProgressIndicator(),
            Expanded(
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (context, i) {
                  final r = _results[i];
                  final name = (r['name'] as String?) ?? '';
                  final sugars = (r['sugars_per_100g'] as double?) ?? 0.0;
                  final protein = (r['protein_per_100g'] as double?) ?? 0.0;
                  final fiber = (r['fiber_per_100g'] as double?) ?? 0.0;
                  final calories = (r['calories_per_100g'] as double?) ?? 0.0;
                  return ListTile(
                    title: Text(name),
                    subtitle: Text(
                      'Sugar: ${sugars.toStringAsFixed(1)} g / 100g • Protein: ${protein.toStringAsFixed(1)} g • Fiber: ${fiber.toStringAsFixed(1)} g',
                    ),
                    onTap: () {
                      Navigator.pop(context, {
                        'name': name,
                        'sugars_per_100g': sugars,
                        'protein_per_100g': protein,
                        'fiber_per_100g': fiber,
                        'calories_per_100g': calories,
                        'glycemic_index': r['glycemic_index'],
                      });
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
