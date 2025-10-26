/// Small fallback glycemic index table for common foods.
/// Values are approximate and intended as a best-effort fallback when
/// APIs don't provide GI.
const Map<String, double> _localGlycemicIndex = {
  'white bread': 70.0,
  'brown rice': 50.0,
  'apple': 36.0,
  'banana': 51.0,
  'potato': 78.0,
  'rice': 50.0,
  'oatmeal': 55.0,
  'orange': 42.0,
  'whole wheat bread': 69.0,
  'cornflakes': 81.0,
  'brown bread': 69.0,
  'white rice': 73.0,
};

double? lookupLocalGlycemicIndex(String name) {
  if (name.isEmpty) return null;
  final s = name.toLowerCase();
  // direct lookup
  if (_localGlycemicIndex.containsKey(s)) return _localGlycemicIndex[s];
  // fuzzy: check if any key is a substring of the name
  for (final entry in _localGlycemicIndex.entries) {
    if (s.contains(entry.key)) return entry.value;
  }
  return null;
}
