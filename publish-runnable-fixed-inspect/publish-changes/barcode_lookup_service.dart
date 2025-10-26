import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_keys.dart';
import 'nutrition_merge.dart';

class BarcodeLookupService {
  /// Returns: {name, sugars_per_100g, sugars_serving, serving_size} or null.
  static Future<double?> fetchGlycemicIndex(String foodName) async {
    // Only attempt Spoonacular lookup when an API key is configured.
    if (foodName.isEmpty) return null;
    if (spoonacularApiKey == null || spoonacularApiKey.isEmpty) return null;
    try {
      final url = Uri.parse(
        'https://api.spoonacular.com/food/ingredients/search?query=${Uri.encodeComponent(foodName)}&apiKey=$spoonacularApiKey',
      );
      final res = await http.get(url);
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data['results'] == null || data['results'].isEmpty) return null;
      final id = data['results'][0]['id'];
      if (id == null) return null;
      // Now fetch detailed info for this ingredient
      final infoUrl = Uri.parse(
        'https://api.spoonacular.com/food/ingredients/$id/information?amount=100&unit=gram&apiKey=$spoonacularApiKey',
      );
      final infoRes = await http.get(infoUrl);
      if (infoRes.statusCode != 200) return null;
      final info = jsonDecode(infoRes.body);
      // Spoonacular may not always provide GI, but if present, it will be in nutrition.properties
      if (info['nutrition'] != null && info['nutrition']['properties'] != null) {
        final props = info['nutrition']['properties'] as List;
        final giProp = props.firstWhere(
          (p) =>
              (p['name'] as String?)?.toLowerCase().contains('glycemic index') ??
              false,
          orElse: () => null,
        );
        if (giProp != null && giProp['amount'] != null) {
          return (giProp['amount'] as num).toDouble();
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> fetchProduct(String barcode) async {
    final results = <Map<String, dynamic>>[];
    // First, try Nutritionix UPC lookup (best barcode coverage for branded products)
    try {
      final nxUrl = Uri.parse(
        'https://trackapi.nutritionix.com/v2/search/item?upc=$barcode',
      );
      final nxRes = await http.get(
        nxUrl,
        headers: {
          'x-app-id': nutritionixAppId,
          'x-app-key': nutritionixAppKey,
        },
      );
      if (nxRes.statusCode == 200) {
        final nxJson = jsonDecode(nxRes.body);
        // Nutritionix returns an `foods` array for item lookups
        final foods = (nxJson['foods'] as List?) ?? [];
        if (foods.isNotEmpty) {
          final f = foods[0] as Map<String, dynamic>;
          final name = (f['food_name'] ?? f['name'] ?? '').toString();
          double caloriesPerServing = 0.0;
          double proteinPerServing = 0.0;
          double fiberPerServing = 0.0;
          double sugarsPerServing = 0.0;
          String servingSize =
              (f['serving_qty'] != null && f['serving_unit'] != null)
              ? '${f['serving_qty']} ${f['serving_unit']}'
              : (f['serving_weight_grams'] != null
                    ? '${f['serving_weight_grams']} g'
                    : '');
          try {
            caloriesPerServing = ((f['nf_calories'] ?? 0) as num).toDouble();
            proteinPerServing = ((f['nf_protein'] ?? 0) as num).toDouble();
            fiberPerServing = ((f['nf_dietary_fiber'] ?? 0) as num).toDouble();
            sugarsPerServing = ((f['nf_sugars'] ?? 0) as num).toDouble();
          } catch (_) {}

          results.add({
            'name': name,
            'calories_per_serving': caloriesPerServing,
            'protein_per_serving': proteinPerServing,
            'fiber_per_serving': fiberPerServing,
            'sugars_per_serving': sugarsPerServing,
            'serving_size': servingSize,
            'source': 'nutritionix',
            'is_estimated': false,
            'glycemic_index': await fetchGlycemicIndex(name),
          });
        }
      }
    } catch (_) {}

    // Try Spoonacular only when a key is configured; otherwise skip to OpenFoodFacts.
    if (spoonacularApiKey != null && spoonacularApiKey.isNotEmpty) {
      try {
        final spUrl = Uri.parse('https://api.spoonacular.com/food/products/upc/$barcode?apiKey=$spoonacularApiKey');
        final spRes = await http.get(spUrl);
        if (spRes.statusCode == 200) {
          final spJson = jsonDecode(spRes.body);
          final name = (spJson['title'] ?? spJson['name'] ?? spJson['product']?['product_name'] ?? '').toString();
          double sugarsPer100 = 0.0;
          double proteinPer100 = 0.0;
          double fiberPer100 = 0.0;
          double caloriesPer100 = 0.0;
          double? sugarsPerServing;
          String servingSize = '';

          dynamic nutrition = spJson['nutrition'] ?? spJson['product']?['nutrition'];
          if (spJson['servings'] != null) {
            try {
              final s = spJson['servings'];
              final size = s['size'];
              final unit = s['unit'];
              if (size != null && unit != null) servingSize = '$size $unit';
            } catch (_) {}
          }

          if (nutrition != null && nutrition['nutrients'] != null) {
            final nutrients = nutrition['nutrients'] as List;
            T? find<T>(String key, T Function(Map) extractor) {
              try {
                final n = nutrients.firstWhere((m) {
                  final nm = (m['name'] as String?)?.toLowerCase();
                  return nm != null && nm.contains(key);
                }, orElse: () => null);
                if (n != null) return extractor(n as Map);
              } catch (_) {}
              return null;
            }
            final sugarN = find<double>('sugar', (m) => ((m['amount'] ?? 0) as num).toDouble());
            if (sugarN != null) sugarsPer100 = sugarN;
            final proteinN = find<double>('protein', (m) => ((m['amount'] ?? 0) as num).toDouble());
            if (proteinN != null) proteinPer100 = proteinN;
            final fiberN = find<double>('fiber', (m) => ((m['amount'] ?? 0) as num).toDouble());
            if (fiberN != null) fiberPer100 = fiberN;
            final calN = find<double>('calorie', (m) => ((m['amount'] ?? 0) as num).toDouble()) ?? find<double>('energy', (m) => ((m['amount'] ?? 0) as num).toDouble());
            if (calN != null) caloriesPer100 = calN;
          }

          try {
            if (spJson['servings'] != null && spJson['servings']['serving'] != null && spJson['servings']['serving']['nutrients'] != null) {
              final sNutrients = spJson['servings']['serving']['nutrients'] as List;
              for (final n in sNutrients) {
                final nm = (n['name'] as String?)?.toLowerCase() ?? '';
                final amt = ((n['amount'] ?? 0) as num).toDouble();
                if (nm.contains('calorie')) {}
                if (nm.contains('sugar')) sugarsPerServing = amt;
              }
            }
          } catch (_) {}

          if (name.isNotEmpty || sugarsPer100 > 0 || proteinPer100 > 0 || fiberPer100 > 0 || caloriesPer100 > 0) {
            final glycemicIndex = await fetchGlycemicIndex(name);
            results.add({
              'name': name,
              'calories_per_serving': null,
              'protein_per_serving': null,
              'fiber_per_serving': null,
              'sugars_per_serving': sugarsPerServing,
              'calories_per_100g': caloriesPer100 > 0 ? caloriesPer100 : null,
              'protein_per_100g': proteinPer100 > 0 ? proteinPer100 : null,
              'fiber_per_100g': fiberPer100 > 0 ? fiberPer100 : null,
              'sugars_per_100g': sugarsPer100 > 0 ? sugarsPer100 : null,
              'serving_size': servingSize,
              'glycemic_index': glycemicIndex,
              'source': 'spoonacular',
              'is_estimated': false,
            });
          }
        }
      } catch (_) {}
    }

    // If Spoonacular didn't return usable data, fall back to OpenFoodFacts
    final url = Uri.parse(
      'https://world.openfoodfacts.org/api/v2/product/$barcode.json',
    );
    final res = await http.get(url);
    if (res.statusCode != 200) {
      if (results.isEmpty) return null;
      return mergeNutrition(results);
    }

    final json = jsonDecode(res.body);
    if (json['status'] != 1) {
      if (results.isEmpty) return null;
      return mergeNutrition(results);
    }

    final p = json['product'] ?? {};
    final nutr = p['nutriments'] ?? {};
    final name = (p['product_name'] ?? '').toString();

    // Fetch glycemic index from Spoonacular
    final glycemicIndex = await fetchGlycemicIndex(name);

    results.add({
      'name': name,
      'sugars_per_100g': (nutr['sugars_100g'] ?? nutr['sugars'] ?? 0)
          .toDouble(),
      // normalize key name to match mergeNutrition expectations
      'sugars_per_serving': (nutr['sugars_serving'] ?? 0).toDouble(),
      'serving_size': (p['serving_size'] ?? '').toString(),
      // New macro fields (per 100g when available)
      'protein_per_100g':
          (nutr['proteins_100g'] ??
                  nutr['protein_100g'] ??
                  nutr['proteins'] ??
                  0)
              .toDouble(),
      'fiber_per_100g':
          (nutr['fiber_100g'] ?? nutr['fibres_100g'] ?? nutr['fiber'] ?? 0)
              .toDouble(),
      'calories_per_100g':
          (nutr['energy-kcal_100g'] ??
                  nutr['calories_100g'] ??
                  nutr['energy_100g'] ??
                  nutr['energy-kcal'] ??
                  nutr['calories'] ??
                  0)
              .toDouble(),
      'glycemic_index': glycemicIndex,
      'source': 'openfoodfacts',
      'is_estimated': true,
    });

    if (results.isEmpty) return null;
    final merged = mergeNutrition(results);

    // Normalize: if serving size contains grams, expose portion_g so callers
    // that expect search-like results can compute grams easily.
    try {
      final servingLabel = (merged['serving_size'] as String?) ?? '';
      final m = RegExp(r"(\d+(?:\.\d+)?)\s?g", caseSensitive: false).firstMatch(servingLabel);
      if (m != null) {
        final g = double.tryParse(m.group(1)!) ?? 0.0;
        if (g > 0) merged['portion_g'] = g;
      }
    } catch (_) {}

    // If we have sugars_per_serving and portion_g, compute sugars_per_100g for parity with search results
    try {
      final sugarsPerServing = (merged['sugars_per_serving'] as num?)?.toDouble();
      final portionG = (merged['portion_g'] as num?)?.toDouble();
      if (sugarsPerServing != null && portionG != null && portionG > 0) {
        merged['sugars_per_100g'] = (sugarsPerServing * 100.0) / portionG;
      }
    } catch (_) {}

    // Provide legacy alias keys expected by older callers (backwards compatibility)
    try {
      // ensure numeric canonical values are doubles when present
      double? asDouble(dynamic v) {
        if (v == null) return null;
        if (v is num) return v.toDouble();
        try {
          return double.parse(v.toString());
        } catch (_) {
          return null;
        }
      }

      // per-serving aliases
      final sPer = asDouble(merged['sugars_per_serving']) ?? asDouble(merged['sugars_serving']);
      if (sPer != null) merged['sugars_serving'] = sPer;
      final pPer = asDouble(merged['protein_per_serving']) ?? asDouble(merged['protein_serving']);
      if (pPer != null) merged['protein_serving'] = pPer;
      final fPer = asDouble(merged['fiber_per_serving']) ?? asDouble(merged['fiber_serving']);
      if (fPer != null) merged['fiber_serving'] = fPer;
      final cPer = asDouble(merged['calories_per_serving']) ?? asDouble(merged['calories_serving']);
      if (cPer != null) merged['calories_serving'] = cPer;

      // ensure per-100g aliases present
      final s100 = asDouble(merged['sugars_per_100g']) ?? asDouble(merged['sugars_100g']);
      if (s100 != null) merged['sugars_100g'] = s100;
      final p100 = asDouble(merged['protein_per_100g']) ?? asDouble(merged['protein_100g']);
      if (p100 != null) merged['protein_100g'] = p100;
      final f100 = asDouble(merged['fiber_per_100g']) ?? asDouble(merged['fiber_100g']);
      if (f100 != null) merged['fiber_100g'] = f100;
      final c100 = asDouble(merged['calories_per_100g']) ?? asDouble(merged['calories_100g']);
      if (c100 != null) merged['calories_100g'] = c100;
    } catch (_) {}

    return merged;
  }

  /// Search Spoonacular ingredients by name and return up to [number] results.
  /// Each result contains: {id, name, sugars_per_100g (double), glycemic_index (double?)}
  static Future<List<Map<String, dynamic>>> searchFoods(
    String query, {
    int number = 5,
  }) async {
    // simple in-memory cache
    _searchCache ??= {};
    final cacheKey = '${query.toLowerCase()}|$number';
    final now = DateTime.now();
    if (_searchCache!.containsKey(cacheKey)) {
      final entry = _searchCache![cacheKey]!;
      final age = now.difference(entry['ts'] as DateTime).inMinutes;
      if (age < 60) {
        return List<Map<String, dynamic>>.from(entry['data'] as List);
      }
    }
    if (query.isEmpty) return [];

    // Prefer OpenFoodFacts for search (free, no key). Only use Spoonacular if
    // a spoonacular key is explicitly configured.
    final of = await _searchOpenFoodFacts(query, number: number);
    final out = <Map<String, dynamic>>[];
    if (of.isNotEmpty) {
      out.addAll(of);
    } else if (spoonacularApiKey != null && spoonacularApiKey.isNotEmpty) {
      // fallback to Spoonacular when configured
      try {
        final url = Uri.parse('https://api.spoonacular.com/food/ingredients/search?query=${Uri.encodeComponent(query)}&number=$number&apiKey=$spoonacularApiKey');
        final res = await http.get(url);
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          final results = (data['results'] as List?) ?? [];
          for (final r in results) {
            try {
              final id = r['id'];
              final name = (r['name'] ?? '').toString();
              final infoUrl = Uri.parse('https://api.spoonacular.com/food/ingredients/$id/information?amount=100&unit=gram&apiKey=$spoonacularApiKey');
              final infoRes = await http.get(infoUrl);
              if (infoRes.statusCode != 200) continue;
              final info = jsonDecode(infoRes.body);
              double sugarsPer100g = 0.0;
              double proteinPer100g = 0.0;
              double fiberPer100g = 0.0;
              double caloriesPer100g = 0.0;
              if (info['nutrition'] != null && info['nutrition']['nutrients'] != null) {
                final nutrients = info['nutrition']['nutrients'] as List;
                dynamic sugarN;
                for (final n in nutrients) {
                  final nm = (n['name'] as String?)?.toLowerCase() ?? '';
                  final amt = ((n['amount'] ?? 0) as num).toDouble();
                  if (nm.contains('sugar')) sugarN = amt;
                  if (nm.contains('protein')) proteinPer100g = amt;
                  if (nm.contains('fiber') || nm.contains('fibre')) fiberPer100g = amt;
                  if (nm.contains('calorie') || nm.contains('energy')) caloriesPer100g = amt;
                }
                if (sugarN != null) sugarsPer100g = sugarN as double;
              }
              final gi = await fetchGlycemicIndex(name);
              out.add({'id': id, 'name': name, 'sugars_per_100g': sugarsPer100g, 'protein_per_100g': proteinPer100g, 'fiber_per_100g': fiberPer100g, 'calories_per_100g': caloriesPer100g, 'glycemic_index': gi});
            } catch (_) {
              continue;
            }
          }
        }
      } catch (_) {}
    }

    // save to cache
    _searchCache![cacheKey] = {'ts': now, 'data': out};

    return out;
  }

  static Map<String, Map<String, Object>>? _searchCache;

  /// Search OpenFoodFacts (multilingual, crowd-sourced) for products matching [query].
  static Future<List<Map<String, dynamic>>> _searchOpenFoodFacts(
    String query, {
    int number = 5,
  }) async {
    final url = Uri.parse(
      'https://world.openfoodfacts.org/cgi/search.pl?search_terms=${Uri.encodeComponent(query)}&search_simple=1&action=process&json=1&page_size=$number',
    );

    try {
      final res = await http.get(url);
      if (res.statusCode != 200) return [];
      final jsonBody = jsonDecode(res.body);
      final products = (jsonBody['products'] as List?) ?? [];
      final out = <Map<String, dynamic>>[];

      for (final p in products) {
        try {
          final name = (p['product_name'] ?? p['generic_name'] ?? '')
              .toString();
          if (name.isEmpty) continue;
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
          final id = (p['id'] ?? p['code'] ?? '').toString();

          out.add({
            'id': id,
            'name': name,
            'sugars_per_100g': sugars,
            'protein_per_100g': protein,
            'fiber_per_100g': fiber,
            'calories_per_100g': calories,
            'glycemic_index': null,
          });
        } catch (_) {
          continue;
        }
      }

      return out;
    } catch (_) {
      return [];
    }
  }
}
