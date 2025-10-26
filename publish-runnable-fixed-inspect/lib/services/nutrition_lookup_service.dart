import 'dart:convert';
import 'package:http/http.dart' as http;
import 'barcode_lookup_service.dart';
import 'api_keys.dart';

class NutritionLookupService {
  static final Map<String, Map<String, dynamic>> _cache = {};

  /// Try to parse a serving-size string like "1 serving (182 g)" or "100 g".
  static double? _parseServingGramsFromLabel(String? label) {
    if (label == null || label.trim().isEmpty) return null;
    try {
      final m = RegExp(r"(\d+(?:\.\d+)?)\s?g", caseSensitive: false).firstMatch(label);
      if (m != null) return double.parse(m.group(1)!);
    } catch (_) {}
    return null;
  }

  /// Estimate grams per serving for a given food name or lookup info.
  /// Priority: explicit serving label (grams) in `info`, then known common
  /// item defaults (apple, banana, slice, egg, cup yogurt), otherwise
  /// fallback to `defaultGram` (100g).
  static double estimateServingGrams(String name, [Map<String, dynamic>? info, double defaultGram = 100.0]) {
    // 1) try to read explicit serving size from info
    try {
      final servingLabel = (info != null ? (info['serving_size'] as String?) : null) ?? '';
      final parsed = _parseServingGramsFromLabel(servingLabel);
      if (parsed != null && parsed > 0) return parsed;
    } catch (_) {}

    // 2) use common-item defaults keyed by name
    final key = name.toLowerCase();
    final Map<String, double> defaults = {
      'apple': 182.0, // medium apple
      'banana': 118.0, // medium banana
      'orange': 131.0,
      'egg': 50.0,
      'slice': 30.0, // generic slice (bread)
      'bread': 30.0,
      'toast': 30.0,
      'cup': 240.0,
      'yogurt': 150.0,
      'milk': 240.0,
      'slice pizza': 107.0,
      'cookie': 16.0,
      'donut': 60.0,
      'muffin': 113.0,
    };
    for (final k in defaults.keys) {
      if (key.contains(k)) return defaults[k]!;
    }

    // 3) fallback: try to parse grams from other known fields
    try {
      if (info != null) {
        if (info['serving_grams'] != null) return (info['serving_grams'] as num).toDouble();
        if (info['portion_g'] != null) return (info['portion_g'] as num).toDouble();
      }
    } catch (_) {}

    // final fallback
    return defaultGram;
  }

  /// Estimate a glycemic index from sugars per 100g.
  /// Returns null when no estimate is possible (per100 <= 0).
  static double? estimateGlycemicIndexFromPer100(double per100) {
    if (per100 <= 0) return null;
    final est = 20.0 + (per100 * 0.8);
    return est > 100.0 ? 100.0 : est;
  }

  /// Lookup nutrition by a free-text food name. Returns a map with keys:
  /// {name, calories_per_100g (double?), calories_per_serving (double?),
  ///  sugars_per_100g (double?), protein_per_100g (double?), fiber_per_100g (double?),
  ///  serving_size (String?)}
  static Future<Map<String, dynamic>?> lookupByName(String name) async {
    final key = name.toLowerCase().trim();
    if (key.isEmpty) return null;
    if (_cache.containsKey(key)) return _cache[key];

    // First try Spoonacular search via existing BarcodeLookupService.searchFoods
    try {
      final foods = await BarcodeLookupService.searchFoods(name, number: 5);
      if (foods.isNotEmpty) {
        final best = foods.first;
        final result = {
          'name': best['name'] ?? name,
          'sugars_per_100g': (best['sugars_per_100g'] ?? 0).toDouble(),
          'protein_per_100g': (best['protein_per_100g'] ?? 0).toDouble(),
          'fiber_per_100g': (best['fiber_per_100g'] ?? 0).toDouble(),
          'calories_per_100g': (best['calories_per_100g'] ?? 0).toDouble(),
          'glycemic_index': best['glycemic_index'],
          'source': 'spoonacular',
        };
        _cache[key] = result;
        return result;
      }
    } catch (_) {
      // ignore and fall back
    }

    // Fallback: OpenFoodFacts search (simpler endpoint)
    try {
      final url = Uri.parse(
        'https://world.openfoodfacts.org/cgi/search.pl?search_terms=${Uri.encodeComponent(name)}&search_simple=1&action=process&json=1&page_size=5',
      );
      final res = await http.get(url);
      if (res.statusCode == 200) {
        final jsonBody = jsonDecode(res.body);
        final products = (jsonBody['products'] as List?) ?? [];
        if (products.isNotEmpty) {
          final p = products.first;
          final nutr = p['nutriments'] ?? {};
          final sugars =
              ((nutr['sugars_100g'] ?? nutr['sugars'] ?? 0) as num?)
                  ?.toDouble() ??
              0.0;
          final protein =
              ((nutr['proteins_100g'] ??
                          nutr['protein_100g'] ??
                          nutr['proteins'] ??
                          0)
                      as num?)
                  ?.toDouble() ??
              0.0;
          final fiber =
              ((nutr['fiber_100g'] ?? nutr['fibres_100g'] ?? nutr['fiber'] ?? 0)
                      as num?)
                  ?.toDouble() ??
              0.0;
          final calories =
              ((nutr['energy-kcal_100g'] ??
                          nutr['calories_100g'] ??
                          nutr['energy_100g'] ??
                          nutr['energy-kcal'] ??
                          nutr['calories'] ??
                          0)
                      as num?)
                  ?.toDouble() ??
              0.0;
          final gi = await BarcodeLookupService.fetchGlycemicIndex(
            (p['product_name'] ?? p['generic_name'] ?? name).toString(),
          );
          final result = {
            'name': (p['product_name'] ?? p['generic_name'] ?? name).toString(),
            'sugars_per_100g': sugars,
            'protein_per_100g': protein,
            'fiber_per_100g': fiber,
            'calories_per_100g': calories,
            'glycemic_index': gi,
            'source': 'openfoodfacts',
          };
          _cache[key] = result;
          return result;
        }
      }
    } catch (_) {
      // ignore
    }

    // Final fallback: Edamam Food Database parse (requires app id/key)
    try {
      final edUrl = Uri.parse(
        'https://api.edamam.com/api/food-database/v2/parser?ingr=${Uri.encodeComponent(name)}&app_id=$edamamAppId&app_key=$edamamAppKey',
      );
      final edRes = await http.get(edUrl);
      if (edRes.statusCode == 200) {
        final edJson = jsonDecode(edRes.body);
        final parsed = (edJson['parsed'] as List?) ?? [];
        final hints = (edJson['hints'] as List?) ?? [];
        Map<String, dynamic>? item;
        if (parsed.isNotEmpty) {
          item = parsed[0]['food'] as Map<String, dynamic>?;
        } else if (hints.isNotEmpty) {
          item = hints[0]['food'] as Map<String, dynamic>?;
        }
        if (item != null) {
          final nutrients = item['nutrients'] ?? {};
          final calories =
              ((nutrients['ENERC_KCAL'] ?? 0) as num?)?.toDouble() ?? 0.0;
          final protein =
              ((nutrients['PROCNT'] ?? 0) as num?)?.toDouble() ?? 0.0;
          final fiber = ((nutrients['FIBTG'] ?? 0) as num?)?.toDouble() ?? 0.0;
          final sugars = ((nutrients['SUGAR'] ?? 0) as num?)?.toDouble() ?? 0.0;
          final gi = await BarcodeLookupService.fetchGlycemicIndex(
            (item['label'] ?? name).toString(),
          );
          final result = {
            'name': (item['label'] ?? name).toString(),
            'calories_per_100g': calories,
            'protein_per_100g': protein,
            'fiber_per_100g': fiber,
            'sugars_per_100g': sugars,
            'glycemic_index': gi,
            'source': 'edamam',
          };
          _cache[key] = result;
          return result;
        }
      }
    } catch (_) {
      // ignore
    }

    return null;
  }
}
