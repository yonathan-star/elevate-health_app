import 'package:flutter/material.dart';
import 'dart:async';
import 'package:elevate_health_app/services/image_classifier.dart';
// classifier_config not needed: we enforce the pseudo color classifier here
import 'package:image_picker/image_picker.dart';
import 'package:elevate_health_app/services/nutrition_lookup_service.dart';

// Note: This screen currently uses a demo on-device classifier. Replace with
// a TFLite-backed classifier for production accuracy.

class FoodPhotoScreen extends StatefulWidget {
  const FoodPhotoScreen({super.key});

  @override
  State<FoodPhotoScreen> createState() => _FoodPhotoScreenState();
}

class _FoodPhotoScreenState extends State<FoodPhotoScreen> {
  late final ImageClassifier classifier;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    // Enforce a single runtime classifier: always use the shared
    // `imageClassifier` instance (defaults to PseudoColorClassifier).
    classifier = imageClassifier;
    classifier.load();
  }

  Future<bool?> _showRetryDialog() {
    // Use a post-frame callback to ensure we don't use BuildContext across
    // async gaps from the caller. Check `mounted` before showing the dialog.
    final completer = Completer<bool?>();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        completer.complete(null);
        return;
      }
      final res = await showDialog<bool>(
        context: context,
        builder: (dctx) => AlertDialog(
          title: const Text('Classification failed'),
          content: const Text(
            'There was a problem classifying the image. Try again?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dctx, true),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
      completer.complete(res);
    });
    return completer.future;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Food Photo',
          style: textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 0),
            Icon(
              Icons.camera_alt_rounded,
              size: 80,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 24),
            Text('Take a photo of your food', style: textTheme.titleMedium),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _processing
                  ? null
                  : () async {
                      setState(() => _processing = true);
                      final labels = await _captureAndClassify();
                      if (!mounted) return;
                      setState(() => _processing = false);
                      if (labels == null) {
                        final retry = await _showRetryDialog();
                        if (retry == true) {
                          if (!mounted) return;
                          setState(() => _processing = true);
                          final labels2 = await _captureAndClassify();
                          if (!mounted) return;
                          setState(() => _processing = false);
                          if (labels2 != null) {
                            _showSuggestions(labels2);
                          }
                        }
                        return;
                      }
                      if (!mounted) return;
                      _showSuggestions(labels);
                    },
              icon: _processing
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.camera_alt_rounded),
              label: _processing
                  ? const Text('Processing...')
                  : const Text('Capture Photo'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Or scan a barcode for packaged foods.',
              style: textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  // Note: we use a single _captureAndClassify() implementation below that
  // always invokes the shared `imageClassifier`. The old signature that
  // accepted a `model` named parameter was removed to enforce the single
  // pseudo-classifier policy.

  Future<List<ImageLabel>?> _captureAndClassify() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (picked == null) return null;
      final bytes = await picked.readAsBytes();
      // always use the shared pseudo color classifier runtime
      return await classifier.classifyFromBytes(bytes, model: null);
    } catch (e, st) {
      debugPrint('capture/classify error: $e\n$st');
      return null;
    }
  }

  void _showSuggestions(List<ImageLabel> labels) {
    // Schedule the bottom sheet on the next frame and use the state's
    // `context` after verifying the widget is still mounted. Do not capture
    // an external BuildContext across async gaps inside the sheet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        builder: (sheetCtx) {
          return Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Did you mean...?',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...labels.map(
                  (l) => ListTile(
                    title: Text(l.label),
                    subtitle: Text(
                      'Confidence: ${(l.score * 100).toStringAsFixed(0)}%',
                    ),
                    onTap: () async {
                      // Close the sheet first, then show the Add dialog immediately.
                      Navigator.pop(sheetCtx);

                      // Start lookup but do not await it — show the dialog right away
                      final lookupFuture = NutritionLookupService.lookupByName(l.label);

                      final gramsController = TextEditingController();

                      final confirmed = await showDialog<double?>(
                        context: context,
                        builder: (dctx) => FutureBuilder<Map<String, dynamic>?>(
                          future: lookupFuture,
                          builder: (ctx, snap) {
                            final info = snap.data;

                            // try to prefill with serving size if available (only once)
                            final servingLabel = (info?['serving_size'] as String?) ?? '';
                            double? parseGrams(String label) {
                              try {
                                final m = RegExp(r"(\d+(?:\.\d+)?)\s?g", caseSensitive: false).firstMatch(label);
                                if (m != null) return double.parse(m.group(1)!);
                              } catch (_) {}
                              return null;
                            }

                            if (gramsController.text.isEmpty) {
                              final prefill = NutritionLookupService.estimateServingGrams(l.label, info, 100.0);
                              gramsController.text = prefill.toStringAsFixed(0);
                            }

                            return AlertDialog(
                              title: Text('Add ${l.label}'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (snap.connectionState == ConnectionState.waiting)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 12.0),
                                      child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator())),
                                    ),
                                  if (info != null)
                                    Text('Source: ${info['source'] ?? '—'}'),
                                  if (info != null)
                                    Text(
                                      'Per 100g — Calories: ${(info['calories_per_100g'] ?? info['calories'] ?? 'n/a')} • Protein: ${(info['protein_per_100g'] ?? 'n/a')} g • Fiber: ${(info['fiber_per_100g'] ?? 'n/a')} g',
                                    ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: gramsController,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'Amount (grams)'),
                                  ),
                                ],
                              ),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('Cancel')),
                                FilledButton(onPressed: () {
                                  final g = double.tryParse(gramsController.text.trim());
                                  Navigator.pop(dctx, g);
                                }, child: const Text('Add')),
                              ],
                            );
                          },
                        ),
                      );

                      if (confirmed == null) return;

                      // Ensure we have the lookup result (await if still pending).
                      final info = await lookupFuture;

                      // compute nutrition based on per-100g info
                      double toDouble(dynamic v) {
                        if (v == null) return 0.0;
                        if (v is num) return v.toDouble();
                        try {
                          return double.parse(v.toString());
                        } catch (_) {
                          return 0.0;
                        }
                      }

                      final cal100 = toDouble(
                        info?['calories_per_100g'] ?? info?['calories'] ?? 0.0,
                      );
                      final prot100 = toDouble(
                        info?['protein_per_100g'] ?? 0.0,
                      );
                      final fiber100 = toDouble(info?['fiber_per_100g'] ?? 0.0);
                      // sugar per 100g if available
                      double sugar100 = toDouble(info?['sugars_per_100g'] ?? info?['sugars'] ?? 0.0);

                      // sensible fallback sugar estimates for common fruits
                      final fallback = <String, double>{
                        'apple': 10.0,
                        'banana': 12.0,
                      };
                      final labelKey = l.label.toLowerCase();
                      if (sugar100 <= 0) {
                        for (final k in fallback.keys) {
                          if (labelKey.contains(k)) {
                            sugar100 = fallback[k]!;
                            break;
                          }
                        }
                      }

                      final totalCalories = (cal100 * confirmed / 100.0).round();
                      final totalProtein = (prot100 * confirmed / 100.0).round();
                      final totalFiber = (fiber100 * confirmed / 100.0).round();
                      final totalSugar = (sugar100 * confirmed / 100.0);

                      final gi = NutritionLookupService.estimateGlycemicIndexFromPer100(sugar100);

                      final item = {
                        'name': l.label,
                        'cal': totalCalories,
                        'protein': totalProtein,
                        'fiber': totalFiber,
                        'sugar': totalSugar,
                        'servings': 1.0,
                        'serving_grams': confirmed,
                        if (gi != null) 'glycemic_index': gi,
                      };

                      // Return the item to the caller (HomeScreen) by popping the
                      // entire FoodPhotoScreen with the item as a result.
                      if (mounted) Navigator.pop(context, item);
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    });
  }
}
