// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../providers/sugar_provider.dart';
import 'package:elevate_health_app/services/barcode_lookup_service.dart';

class SugarInputCard extends StatefulWidget {
  const SugarInputCard({super.key});

  @override
  State<SugarInputCard> createState() => _SugarInputCardState();
}

class _SugarInputCardState extends State<SugarInputCard> {
  final _sugarController = TextEditingController();
  String _selectedCategory = 'Added Sugar';

  final List<String> _categories = [
    'Added Sugar',
    'Natural Sugar',
    'Hidden Sugar',
  ];

  @override
  void dispose() {
    _sugarController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SugarProvider>(
      builder: (context, sugarProvider, _) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: theme.brightness == Brightness.dark
                ? Border.all(color: colorScheme.secondary, width: 2)
                : null,
            boxShadow: [
              BoxShadow(
                color: const Color.fromRGBO(0, 0, 0, 0.08),
                spreadRadius: 1,
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Quick Add Sugar Intake',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2F5132),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _sugarController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Sugar (grams)',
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
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(
                      Icons.qr_code_scanner,
                      color: Color(0xFF2F5132),
                    ),
                    onPressed: () => _showScanOptions(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                decoration: InputDecoration(
                  labelText: 'Category',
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
                items: _categories
                    .map(
                      (c) => DropdownMenuItem<String>(value: c, child: Text(c)),
                    )
                    .toList(),
                onChanged: (v) =>
                    setState(() => _selectedCategory = v ?? _selectedCategory),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    // Capture context-derived objects before any awaits.
                    final messenger = ScaffoldMessenger.of(context);
                    final focus = FocusScope.of(context);
                    final sugar = double.tryParse(_sugarController.text);
                    if (sugar != null && sugar > 0) {
                      await sugarProvider.addSugarEntry(
                        sugar,
                        _selectedCategory,
                      );
                      if (!mounted) return;
                      _sugarController.clear();
                      focus.unfocus();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Sugar intake logged successfully!'),
                          backgroundColor: Color(0xFF6ABF69),
                        ),
                      );
                    } else {
                      // avoid using BuildContext after async gaps; messenger is captured
                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Please enter a valid sugar amount'),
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
                    'Save Entry',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Looks up nutrition from Open Food Facts and lets the user confirm servings.
  Future<void> _onBarcodeScanned(BuildContext context, String code) async {
    final localContext = context;
    // Capture provider/messenger early to avoid using BuildContext after awaits
    final provider = localContext.read<SugarProvider>();
    final messenger = ScaffoldMessenger.of(localContext);
    final product = await BarcodeLookupService.fetchProduct(code);

    if (product == null) {
      // Fallback: tell user we couldn't find it
      if (!mounted) return;
      await showDialog(
        context: localContext,
        builder: (ctx) => AlertDialog(
          title: const Text('Barcode scanned'),
          content: Text(
            'Barcode: $code\nNo nutrition info found. Enter sugar manually.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      // Optionally prompt user to open quick add — keep it simple for now
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No nutrition found for scanned barcode.'),
        ),
      );
      return;
    }

    final name = (product['name'] as String?)?.trim() ?? '';
    final perServing = (product['sugars_serving'] as double?) ?? 0.0;
    final per100g = (product['sugars_per_100g'] as double?) ?? 0.0;
    final servingLabel = (product['serving_size'] as String?) ?? '';

    final servingsC = TextEditingController(text: '1');
    double? confirmedGrams;

    if (!mounted) return;
    await showDialog(
      context: localContext,
      barrierDismissible: false,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setState) {
          double calc() {
            final servings = double.tryParse(servingsC.text.trim()) ?? 1.0;
            if (perServing > 0) return perServing * servings;

            // fallback guess: 30g/serving if only per 100g is known
            const assumedServingG = 30.0;
            if (per100g > 0) {
              return (per100g * assumedServingG / 100.0) * servings;
            }

            return 0.0;
          }

          final grams = calc();

          return AlertDialog(
            title: const Text('Nutrition found'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (name.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                Text(
                  'Barcode: $code',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sugar / serving: ${perServing > 0 ? "${perServing.toStringAsFixed(1)} g" : "n/a"}',
                ),
                Text(
                  'Sugar / 100g:   ${per100g > 0 ? "${per100g.toStringAsFixed(1)} g" : "n/a"}',
                ),
                if (servingLabel.isNotEmpty)
                  Text('Serving size: $servingLabel'),
                // Glycemic Index display
                const SizedBox(height: 12),
                if (product['glycemic_index'] != null)
                  Builder(
                    builder: (context) {
                      final gi = product['glycemic_index'] as double;
                      final theme = Theme.of(context);
                      String giLabel;
                      Color giColor;
                      if (gi <= 55) {
                        giLabel = 'Low Glycemic Index';
                        giColor = theme.colorScheme.primary;
                      } else if (gi <= 69) {
                        giLabel = 'Medium Glycemic Index';
                        giColor = Colors.orange;
                      } else {
                        giLabel = 'High Glycemic Index';
                        giColor = Colors.red;
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Glycemic Index: ',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                gi.toStringAsFixed(0),
                                style: TextStyle(
                                  color: giColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: giColor.withAlpha((0.1 * 255).round()),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  giLabel,
                                  style: TextStyle(
                                    color: giColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Lower GI foods are digested more slowly and may help with weight management and blood sugar control.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                if (product['glycemic_index'] == null)
                  const Text(
                    'Glycemic Index: Not available for this food.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: servingsC,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'How many servings did you consume?',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                Text('Calculated sugar: ${grams.toStringAsFixed(1)} g'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: grams > 0
                    ? () {
                        confirmedGrams = grams;
                        Navigator.pop(ctx);
                      }
                    : null,
                child: const Text('Use this'),
              ),
            ],
          );
        },
      ),
    );

    if (!mounted) return;
    if (confirmedGrams != null && confirmedGrams! > 0) {
      await provider.addSugarEntry(confirmedGrams!, _selectedCategory);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Added ${confirmedGrams!.toStringAsFixed(1)} g from barcode',
          ),
          backgroundColor: const Color(0xFF6ABF69),
        ),
      );
    }
  }

  Future<void> _showScanOptions(BuildContext context) async {
    final localContext = context;
    final choice = await showModalBottomSheet<String>(
      context: localContext,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.qr_code),
            title: const Text('Scan barcode'),
            onTap: () async {
              Navigator.pop(ctx, 'barcode');
            },
          ),
          ListTile(
            leading: const Icon(Icons.search),
            title: const Text('Search food'),
            subtitle: const Text('Search database and estimate sugar'),
            onTap: () => Navigator.pop(ctx, 'search'),
          ),
        ],
      ),
    );

    if (choice == null) return;

    if (choice == 'barcode') {
      final nav = Navigator.of(localContext);
      final code = await nav.push<String?>(
        MaterialPageRoute(builder: (_) => const _BarcodeScannerScreen()),
      );
      if (code == null || code.isEmpty) return;
      await _onBarcodeScanned(localContext, code);
    } else if (choice == 'search') {
      await _showFoodSearch(localContext);
    }
  }

  Future<void> _showFoodSearch(BuildContext context) async {
    final localContext = context;
    // Capture provider/messenger before navigation to avoid using BuildContext after await
    final provider = localContext.read<SugarProvider>();
    final messenger = ScaffoldMessenger.of(localContext);
    final result = await Navigator.push<Map<String, dynamic>?>(
      localContext,
      MaterialPageRoute(builder: (_) => const _FoodSearchScreen()),
    );

    if (result == null) return;

    // result expected: {name, sugars_per_100g, portion_g (double)}
    final sugarsPer100g = (result['sugars_per_100g'] as double?) ?? 0.0;
    final portionG = (result['portion_g'] as double?) ?? 0.0;
    final grams = (sugarsPer100g * portionG) / 100.0;

    if (grams > 0) {
      await provider.addSugarEntry(grams, _selectedCategory);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Added ${grams.toStringAsFixed(1)} g from ${result['name']}',
          ),
          backgroundColor: const Color(0xFF6ABF69),
        ),
      );
    }
  }
}

class _FoodSearchScreen extends StatefulWidget {
  const _FoodSearchScreen();

  @override
  State<_FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends State<_FoodSearchScreen> {
  final _qController = TextEditingController();
  bool _loading = false;
  List<Map<String, dynamic>> _results = [];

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
      final res = await BarcodeLookupService.searchFoods(q, number: 6);
      setState(() {
        _results = res;
      });
    } catch (_) {
      setState(() {
        _results = [];
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF2F5132),
        title: const Text('Search Food'),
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
                  return ListTile(
                    title: Text(name),
                    subtitle: Text(
                      'Sugar per 100g: ${sugars.toStringAsFixed(1)} g',
                    ),
                    onTap: () async {
                      // Capture Navigator before showing dialogs to avoid
                      // context-after-await issues.
                      final nav = Navigator.of(context);
                      // Ask user for portion size in grams
                      final portionC = TextEditingController(text: '100');
                      double? portionG;
                      await showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(name),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Sugar per 100g: ${sugars.toStringAsFixed(1)} g',
                              ),
                              TextField(
                                controller: portionC,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Portion size (g)',
                                ),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () {
                                portionG =
                                    double.tryParse(portionC.text) ?? 0.0;
                                Navigator.pop(ctx);
                              },
                              child: const Text('Use'),
                            ),
                          ],
                        ),
                      );

                      if (portionG == null || portionG! <= 0) return;

                      // Use captured Navigator to pop with result
                      nav.pop({
                        'name': name,
                        'sugars_per_100g': sugars,
                        'portion_g': portionG,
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

class _BarcodeScannerScreen extends StatefulWidget {
  const _BarcodeScannerScreen();

  @override
  State<_BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<_BarcodeScannerScreen> {
  MobileScannerController? _controller;
  bool _isScanning = true;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF2F5132),
        title: const Text(
          'Scan Barcode',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: Icon(_isScanning ? Icons.pause : Icons.play_arrow),
            onPressed: () {
              setState(() {
                _isScanning = !_isScanning;
              });
              if (_isScanning) {
                _controller?.start();
              } else {
                _controller?.stop();
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              if (!_isScanning) return;

              final barcodes = capture.barcodes;
              if (barcodes.isNotEmpty) {
                final barcode = barcodes.first;
                final value = barcode.rawValue;
                if (value != null && value.isNotEmpty) {
                  setState(() {
                    _isScanning = false;
                  });
                  _controller?.stop();
                  Navigator.pop(context, value);
                }
              }
            },
          ),
          if (!_isScanning)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Text(
                  'Scanner paused',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
