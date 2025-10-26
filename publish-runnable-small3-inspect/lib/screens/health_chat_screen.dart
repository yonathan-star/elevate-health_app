// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:elevate_health_app/services/chat_service.dart';
import 'package:elevate_health_app/services/barcode_lookup_service.dart';
import 'package:elevate_health_app/screens/barcode_scanner_screen.dart';
import 'package:elevate_health_app/screens/food_search_screen.dart';

class ElevateScreen extends StatefulWidget {
  const ElevateScreen({super.key});

  @override
  State<ElevateScreen> createState() => _ElevateScreenState();
}

class _ElevateScreenState extends State<ElevateScreen> {
  final _messages = <Map<String, String>>[]; // {from: 'user'|'bot', text: ''}
  List<Map<String, dynamic>> _lastChoices = [];
  int _choicesForIndex = -1;
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    setState(() {
      _messages.add({'from': 'user', 'text': text});
      _sending = true;
    });
    _controller.clear();

    final reply = await ChatService.getReplyStructured(text);

    // Ensure widget still mounted before touching UI/context
    if (!mounted) return;

    // Add bot text
    setState(() {
      _messages.add({'from': 'bot', 'text': reply['text']?.toString() ?? ''});
      _sending = false;
    });

    // If choices are present, track them and the message index so we can render
    // inline chips under the bot message instead of adding a literal marker.
    final choices = (reply['choices'] as List?) ?? [];
    if (choices.isNotEmpty) {
      setState(() {
        _lastChoices = List<Map<String, dynamic>>.from(choices);
        _choicesForIndex = _messages.length - 1; // last bot message index
      });
    }
  }

  // ...existing code...

  Future<void> _handleChoice(Map<String, dynamic> action) async {
    final act = action['action'] as String? ?? 'none';
    if (act == 'scan') {
      final nav = Navigator.of(context);
      // NavigatorState was captured before awaiting navigation.
      final code = await nav.push<String?>(
        MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
      );
      if (!mounted) return;
      if (code != null && code.isNotEmpty) {
        setState(() {
          _messages.add({'from': 'bot', 'text': 'Scanned barcode: $code'});
        });
        final product = await BarcodeLookupService.fetchProduct(code);
        if (!mounted) return;
        if (product != null) {
          final name = (product['name'] as String?) ?? 'Product';
          final per100 = (product['sugars_per_100g'] as double?) ?? 0.0;
          final gi = (product['glycemic_index'] as double?);
          final giText = gi != null ? ' • GI: ${gi.toStringAsFixed(0)}' : '';
          setState(() {
            _messages.add({
              'from': 'bot',
              'text':
                  '$name — ${per100.toStringAsFixed(1)} g sugar / 100g$giText',
            });
          });
          // Prompt user to log this product
          await _promptAndLog(name, per100);
        }
      }
    } else if (act == 'search') {
      final payload = action['payload'] as String?;
      final nav = Navigator.of(context);
      // Captured NavigatorState before awaiting the route push.

      final res = await nav.push<Map<String, dynamic>?>(
        MaterialPageRoute(
          builder: (_) => FoodSearchScreen(initialQuery: payload),
        ),
      );
      if (!mounted) return;
      if (res != null) {
        final name = (res['name'] as String?) ?? 'Food';
        final per100 = (res['sugars_per_100g'] as double?) ?? 0.0;
        setState(() {
          _messages.add({
            'from': 'bot',
            'text': '$name — ${per100.toStringAsFixed(1)} g sugar / 100g',
          });
        });
        await _promptAndLog(name, per100);
      }
    }
    // Clear last choices after handling
    if (mounted) setState(() => _lastChoices = []);
  }

  Future<void> _promptAndLog(String name, double sugarsPer100g) async {
    final portionC = TextEditingController(text: '100');
    String category = 'Added Sugar';
    final categories = ['Added Sugar', 'Natural Sugar', 'Hidden Sugar'];

    // Capture BuildContext-dependent objects before any further async gaps.
    final messenger = ScaffoldMessenger.of(context);

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Log $name'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Sugar per 100g: ${sugarsPer100g.toStringAsFixed(1)} g'),
            TextField(
              controller: portionC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Portion size (g)'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: category,
              items: categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => category = v ?? category,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (save != true) {
      portionC.dispose();
      return;
    }
    final portion = double.tryParse(portionC.text.trim()) ?? 0.0;
    if (portion <= 0) {
      portionC.dispose();
      return;
    }

    final grams = (sugarsPer100g * portion) / 100.0;
    if (!mounted) {
      portionC.dispose();
      return;
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text('Logged ${grams.toStringAsFixed(1)} g from $name'),
      ),
    );
    portionC.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Add intro message if chat just opened
    if (_messages.isEmpty) {
      _messages.add({
        'from': 'bot',
        'text':
            "Hi! I'm Elevate. Ask me anything about sugar, healthy habits, or using the app.",
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Elevate', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onBackground)),
        // No API key action — chat runs on built-in rule-based logic
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (context, i) {
                final m = _messages[i];
                final isUser = m['from'] == 'user';
                return Column(
                  crossAxisAlignment: isUser
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isUser
                              ? const Color(0xFF6ABF69)
                              : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          m['text'] ?? '',
                          style: TextStyle(
                            color: isUser ? Colors.white : Colors.black87,
                          ),
                        ),
                      ),
                    ),
                    // Render inline chips if this message is the one the
                    // assistant attached choices to. We track the index in
                    // _choicesForIndex so we don't add an ugly literal marker.
                    if (!isUser && i == _choicesForIndex)
                      Wrap(
                        spacing: 8,
                        children: _lastChoices.map((c) {
                          return ActionChip(
                            label: Text(c['label']?.toString() ?? ''),
                            onPressed: () async {
                              // call the same flow as when bottom sheet returns this choice
                              await _handleChoice(c);
                              // clear choices after handling
                              setState(() {
                                _lastChoices = [];
                                _choicesForIndex = -1;
                              });
                            },
                          );
                        }).toList(),
                      ),
                  ],
                );
              },
            ),
          ),
          if (_sending) const LinearProgressIndicator(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                        hintText: 'Ask Elevate about sugar, scanning, tips...',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: _send,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => _send(_controller.text),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2F5132),
                    ),
                    child: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
