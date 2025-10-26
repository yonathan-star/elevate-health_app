import 'glycemic_index_data.dart';

/// Merge multiple nutrition maps (from different providers) into a single
/// normalized map. Sources should include keys like:
/// - calories_per_serving, protein_per_serving, fiber_per_serving, sugars_per_serving
/// - calories_per_100g, protein_per_100g, fiber_per_100g, sugars_per_100g
/// Each field in the output will include a value and an `is_estimated` flag
/// if the value was derived from per-100g -> per-serving conversion.
Map<String, dynamic> mergeNutrition(List<Map<String, dynamic>> sources) {
  final out = <String, dynamic>{};

  String pickString(String key) {
    for (final s in sources) {
    if (s.containsKey(key) && s[key] != null && s[key].toString().isNotEmpty) {
      return s[key].toString();
    }
    }
    return '';
  }

  double? pickNum(List<String> keys) {
    for (final k in keys) {
      for (final s in sources) {
        if (s.containsKey(k) && s[k] != null) {
          final v = s[k];
          if (v is num) return v.toDouble();
          try {
            return double.parse(v.toString());
          } catch (_) {}
        }
      }
    }
    return null;
  }

  out['name'] = pickString('name');
  out['serving_size'] = pickString('serving_size');

  // Prefer per-serving values; if missing, derive from per-100g if possible.
  final calServing = pickNum(['calories_per_serving']);
  final cal100 = pickNum(['calories_per_100g']);
  final protServing = pickNum(['protein_per_serving']);
  final prot100 = pickNum(['protein_per_100g']);
  final fiberServing = pickNum(['fiber_per_serving']);
  final fiber100 = pickNum(['fiber_per_100g']);
  final sugarServing = pickNum(['sugars_per_serving']);
  final sugar100 = pickNum(['sugars_per_100g']);

  double? servingWeightGrams() {
    final ss = out['serving_size'] as String?;
    if (ss == null) return null;
    final m = RegExp(
      r"(\d+(?:\.\d+)?)\s?g",
      caseSensitive: false,
    ).firstMatch(ss);
    if (m != null) return double.parse(m.group(1)!);
    return null;
  }

  final sw = servingWeightGrams();
  final assumed = 30.0;

  if (calServing != null) {
    out['calories_per_serving'] = calServing;
    out['calories_per_serving_is_estimated'] = false;
  } else if (cal100 != null) {
    final use = sw ?? assumed;
    out['calories_per_serving'] = cal100 * use / 100.0;
    out['calories_per_serving_is_estimated'] = true;
  }

  if (protServing != null) {
    out['protein_per_serving'] = protServing;
    out['protein_per_serving_is_estimated'] = false;
  } else if (prot100 != null) {
    final use = sw ?? assumed;
    out['protein_per_serving'] = prot100 * use / 100.0;
    out['protein_per_serving_is_estimated'] = true;
  }

  if (fiberServing != null) {
    out['fiber_per_serving'] = fiberServing;
    out['fiber_per_serving_is_estimated'] = false;
  } else if (fiber100 != null) {
    final use = sw ?? assumed;
    out['fiber_per_serving'] = fiber100 * use / 100.0;
    out['fiber_per_serving_is_estimated'] = true;
  }

  if (sugarServing != null) {
    out['sugars_per_serving'] = sugarServing;
    out['sugars_per_serving_is_estimated'] = false;
  } else if (sugar100 != null) {
    final use = sw ?? assumed;
    out['sugars_per_serving'] = sugar100 * use / 100.0;
    out['sugars_per_serving_is_estimated'] = true;
  }

  // Attach per-100g if present
  if (cal100 != null) out['calories_per_100g'] = cal100;
  if (prot100 != null) out['protein_per_100g'] = prot100;
  if (fiber100 != null) out['fiber_per_100g'] = fiber100;
  if (sugar100 != null) out['sugars_per_100g'] = sugar100;

  // glycemic index: prefer explicit field, otherwise use local lookup
  double? gi = pickNum(['glycemic_index']);
  if (gi == null) gi = lookupLocalGlycemicIndex(out['name'] ?? '');
  if (gi != null) out['glycemic_index'] = gi;

  // source: collect from first non-null source
  out['source'] = pickString('source');

  return out;
}
