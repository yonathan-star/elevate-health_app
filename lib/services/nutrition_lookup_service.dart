import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';

class NutritionLookupService {
  static final NutritionLookupService _instance = NutritionLookupService._internal();
  static const Duration _cacheDuration = Duration(days: 30);
  
  final Map<String, Map<String, dynamic>> _cache = {};
  final Map<String, double> defaults = {
    'pasta': 31.0,
    'rice': 28.0,
    'bread': 49.0,
    'potato': 17.0,
    'sweet potato': 20.0,
    'corn': 19.0,
    'beans': 20.0,
    'lentils': 20.0,
  };

  factory NutritionLookupService() {
    return _instance;
  }

  NutritionLookupService._internal();

  Future<double> getCarbsFor(String name) async {
    try {
      final key = name.toLowerCase();
      if (_cache.containsKey(key)) {
        final cached = _cache[key]!;
        final timestamp = cached['_ts'] as DateTime;
        if (DateTime.now().difference(timestamp) < _cacheDuration) {
          return cached['value'] as double;
        }
      }

      // Try loading from Firestore cache first
      try {
        final doc = await FirebaseFirestore.instance
            .collection('nutrition_cache')
            .doc(key)
            .get(const GetOptions(source: Source.serverAndCache));
        
        if (doc.exists) {
          final data = doc.data();
          if (data != null) {
            final val = data['value'] as double;
            final dt = data['_ts'] as Timestamp;
            if (DateTime.now().difference(dt.toDate()) < _cacheDuration) {
              _cache[key] = {'value': val, '_ts': dt.toDate()};
              return val;
            }
          }
        }
      } catch (e) {
        print('Failed to load from Firestore cache: $e');
      }

      // Look for default values
      for (final k in defaults.keys) {
        if (key.contains(k)) {
          return defaults[k]!;
        }
      }

      // Fetch from API and cache result
      final carbs = await _fetchFromApi(name);
      final dt = DateTime.now();
      
      try {
        await FirebaseFirestore.instance
            .collection('nutrition_cache')
            .doc(key)
            .set({
          'value': carbs,
          '_ts': dt,
        });
      } catch (e) {
        print('Failed to cache in Firestore: $e');
      }

      _cache[key] = {
        'value': carbs,
        '_ts': dt,
      };

      return carbs;
    } catch (e) {
      print('Error getting carbs for $name: $e');
      return 0.0;
    }
  }

  Future<double> _fetchFromApi(String name) async {
    try {
      final response = await http.get(
        Uri.parse('https://api.example.com/nutrition?q=$name'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['carbohydrates'] != null) {
          return data['carbohydrates'].toDouble();
        }
      }

      return 0.0;
    } catch (e) {
      print('API fetch error: $e');
      return 0.0;
    }
  }
}