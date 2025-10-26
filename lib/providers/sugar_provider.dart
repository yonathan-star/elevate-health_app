import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';

class SugarProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _sugarEntries = [];
  List<Map<String, dynamic>> _foodEntries = [];
  int _currentStreak = 0;
  int _longestStreak = 0;
  double _dailySugarLimit = 25.0; // grams
  UserProfile? _userProfile;

  List<Map<String, dynamic>> get sugarEntries => _sugarEntries;
  List<Map<String, dynamic>> get foodEntries => _foodEntries;
  int get currentStreak => _currentStreak;
  int get longestStreak => _longestStreak;
  double get dailySugarLimit => _dailySugarLimit;
  UserProfile? get userProfile => _userProfile;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;
  CollectionReference<Map<String, dynamic>> get _userCol =>
      FirebaseFirestore.instance.collection('users');

  DocumentReference<Map<String, dynamic>>? get _docRef =>
      (_uid == null) ? null : _userCol.doc(_uid);

  /// Ensure the user doc exists with default fields.
  Future<void> _ensureUserDoc() async {
    final ref = _docRef;
    if (ref == null) return;

    final snap = await ref.get(const GetOptions(source: Source.serverAndCache));
    if (snap.exists) return;

    // Create with defaults
    await ref.set({
      'sugar_entries': <Map<String, dynamic>>[],
      'food_entries': <Map<String, dynamic>>[],
      'current_streak': 0,
      'longest_streak': 0,
      'daily_sugar_limit': _dailySugarLimit,
      // Helpful metadata for friends/lookup flows
      'email': FirebaseAuth.instance.currentUser?.email,
      'friends': <String>[],
      'incoming_friend_requests': <Map<String, dynamic>>[],
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> loadData() async {
    if (_uid == null) return;
    await _ensureUserDoc();

    final ref = _docRef!;
    final userDoc = await ref.get(
      const GetOptions(source: Source.serverAndCache),
    );
    final data = userDoc.data() ?? {};

    _sugarEntries = List<Map<String, dynamic>>.from(
      data['sugar_entries'] ?? [],
    );
    _foodEntries = List<Map<String, dynamic>>.from(
      data['food_entries'] ?? [],
    );
    _dailySugarLimit = (data['daily_sugar_limit'] ?? 25.0).toDouble();

    _recalculateStreaksFromHistory();
    // Load user profile if present
    if (data['user_profile'] != null) {
      _userProfile = UserProfile.fromJson(
        Map<String, dynamic>.from(data['user_profile']),
      );
    }
    notifyListeners();

    // Refresh from server if cache returned first
    try {
      final fresh = await ref.get(const GetOptions(source: Source.server));
      final freshData = fresh.data() ?? {};
      _sugarEntries = List<Map<String, dynamic>>.from(
        freshData['sugar_entries'] ?? [],
      );
      _foodEntries = List<Map<String, dynamic>>.from(
        freshData['food_entries'] ?? [],
      );
      _dailySugarLimit = (freshData['daily_sugar_limit'] ?? 25.0).toDouble();
      _recalculateStreaksFromHistory();
      notifyListeners();
    } catch (_) {
      // ignore network errors; cache already shown
    }
  }

  Future<void> addSugarEntry(double grams, String category) async {
    if (_uid == null) return;
    await _ensureUserDoc();

    final entry = {
      'date': DateTime.now().toIso8601String(),
      'grams': grams,
      'category': category,
    };

    // Optimistic update
    _sugarEntries.add(entry);
    _recalculateStreaksFromHistory();
    notifyListeners();

    await _saveData();
  }

  /// Add a full food entry (calories, protein, fiber, sugar) and persist it.
  Future<void> addFoodEntry(Map<String, dynamic> entry) async {
    if (_uid == null) return;
    await _ensureUserDoc();

    // Ensure a stable id so UI can reference exact entries for edit/delete
    if (entry['id'] == null) {
      entry['id'] = '${DateTime.now().toIso8601String()}-${math.Random().nextInt(1 << 31)}';
    }
    // entry should contain: id, name, date (iso string), cal, protein, fiber, sugar, meal
    _foodEntries.add(entry);
    notifyListeners();

    await _saveData();
  }

  Future<void> deleteSugarEntry(int index) async {
    if (_uid == null) return;
    await _ensureUserDoc();

    _sugarEntries.removeAt(index);
    _recalculateStreaksFromHistory();
    notifyListeners();

    await _saveData();
  }

  Future<void> updateDailySugarLimit(double limit) async {
    if (_uid == null) return;
    await _ensureUserDoc();

    _dailySugarLimit = limit;
    _recalculateStreaksFromHistory();
    notifyListeners();

    await _saveData();
  }

  Future<void> updateUserProfile({
    required int age,
    required String gender,
    required String healthGoal,
    String name = '',
    double? weightKg,
    double? heightCm,
    String activityLevel = 'sedentary',
  }) async {
    if (_uid == null) return;
    await _ensureUserDoc();
    _userProfile = UserProfile(
      name: name,
      age: age,
      gender: gender,
      healthGoal: healthGoal,
      weightKg: weightKg,
      heightCm: heightCm,
      activityLevel: activityLevel,
    );
    notifyListeners();
    await _saveData();
  }

  /// Compute a daily calorie target using Mifflin-St Jeor + activity factor.
  /// Returns null if required biometric fields are missing.
  double? getDailyCalorieTarget() {
    final profile = _userProfile;
    if (profile == null) return null;
    final weight = profile.weightKg;
    final height = profile.heightCm;
    final age = profile.age;
    final gender = profile.gender;
    if (weight == null || height == null || age == 0) return null;

    // Mifflin-St Jeor BMR
    double bmr;
    if (gender.toLowerCase() == 'female') {
      bmr = 10 * weight + 6.25 * height - 5 * age - 161;
    } else {
      // male or other -> use male baseline
      bmr = 10 * weight + 6.25 * height - 5 * age + 5;
    }

    // activity multiplier
    final act = (profile.activityLevel ?? 'sedentary').toLowerCase();
    double factor;
    switch (act) {
      case 'light':
        factor = 1.375;
        break;
      case 'moderate':
        factor = 1.55;
        break;
      case 'active':
        factor = 1.725;
        break;
      default:
        factor = 1.2;
    }

    var target = bmr * factor;
    // Adjust for goal
    if ((profile.healthGoal ?? '').toLowerCase().contains('loss')) {
      target -= 500; // simple deficit
    }
    return target.roundToDouble();
  }

  Future<void> _saveData() async {
    final ref = _docRef;
    if (ref == null) return;

    await ref.set({
      'sugar_entries': _sugarEntries,
      'food_entries': _foodEntries,
      'current_streak': _currentStreak,
      'longest_streak': _longestStreak,
      'daily_sugar_limit': _dailySugarLimit,
      'user_profile': _userProfile?.toJson(),
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Remove any sugar-only quick entries for today and clear sugar amounts on
  /// any food entries dated today. This is intended as a one-time reset helper.
  Future<void> resetTodaySugarEntries() async {
    if (_uid == null) return;
    await _ensureUserDoc();

    final today = DateTime.now();
    bool changed = false;

    _sugarEntries.removeWhere((e) {
      try {
        final d = DateTime.parse(e['date']);
        final match = d.year == today.year && d.month == today.month && d.day == today.day;
        if (match) changed = true;
        return match;
      } catch (_) {
        return false;
      }
    });

    for (var i = 0; i < _foodEntries.length; i++) {
      try {
        final d = DateTime.parse(_foodEntries[i]['date']);
        if (d.year == today.year && d.month == today.month && d.day == today.day) {
          if ((_foodEntries[i]['sugar'] as num?)?.toDouble() != 0.0) {
            _foodEntries[i]['sugar'] = 0.0;
            changed = true;
          }
        }
      } catch (_) {}
    }

    if (changed) {
      notifyListeners();
      await _saveData();
    }
  }

  /// Delete the first food entry that matches by date (ISO string), name, meal and calories.
  Future<bool> deleteFoodEntry(Map<String, dynamic> match) async {
    if (_uid == null) return false;
    await _ensureUserDoc();
    try {
      int idx = -1;
      // 1) id-based match (most reliable)
      if (match['id'] != null) {
        idx = _foodEntries.indexWhere((e) => e['id'] == match['id']);
      }

      // 2) exact date + name + meal + calories
      if (idx < 0 && match['date'] != null) {
        idx = _foodEntries.indexWhere((e) {
          try {
            if (e['date'] != match['date']) return false;
            if ((e['name'] as String?)?.trim() != (match['name'] as String?)?.trim()) return false;
            if ((e['meal'] as String?) != (match['meal'] as String?)) return false;
            if ((e['calories'] as num?)?.toInt() != (match['calories'] as num?)?.toInt()) return false;
            return true;
          } catch (_) {
            return false;
          }
        });
      }

      // 3) loose match: name + meal + (optional calories) ignoring date - last resort
      if (idx < 0) {
        idx = _foodEntries.indexWhere((e) {
          try {
            if ((e['name'] as String?)?.trim() != (match['name'] as String?)?.trim()) return false;
            if ((e['meal'] as String?) != (match['meal'] as String?)) return false;
            // If calories present in both, try to match; otherwise ignore
            if (e.containsKey('calories') && match.containsKey('calories')) {
              if ((e['calories'] as num?)?.toInt() != (match['calories'] as num?)?.toInt()) return false;
            }
            return true;
          } catch (_) {
            return false;
          }
        });
      }

      if (idx >= 0) {
        _foodEntries.removeAt(idx);
        notifyListeners();
        await _saveData();
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Update the first food entry that matches 'match' with the values from 'updated'.
  Future<void> updateFoodEntry(Map<String, dynamic> match, Map<String, dynamic> updated) async {
    if (_uid == null) return;
    await _ensureUserDoc();
    try {
      final idx = _foodEntries.indexWhere((e) {
        // Prefer id-based match when available
        if (match['id'] != null && e['id'] != null) return e['id'] == match['id'];
        if (e['date'] != match['date']) return false;
        if ((e['name'] as String?)?.trim() != (match['name'] as String?)?.trim()) return false;
        if ((e['meal'] as String?) != (match['meal'] as String?)) return false;
        if ((e['calories'] as num?)?.toInt() != (match['calories'] as num?)?.toInt()) return false;
        return true;
      });
      if (idx >= 0) {
        // merge existing entry with updated values
        final existing = Map<String, dynamic>.from(_foodEntries[idx]);
        updated.forEach((k, v) => existing[k] = v);
        _foodEntries[idx] = existing;
        notifyListeners();
        await _saveData();
      }
    } catch (_) {}
  }

  void _recalculateStreaksFromHistory() {
    final Map<DateTime, double> totalsByDay = {};
    for (final entry in _sugarEntries) {
      final date = DateTime.parse(entry['date']);
      final dayKey = DateTime(date.year, date.month, date.day);
      totalsByDay[dayKey] =
          (totalsByDay[dayKey] ?? 0.0) + (entry['grams'] as num).toDouble();
    }

    int computedLongest = 0;
    int computedCurrent = 0;

    final days = totalsByDay.keys.toList()..sort();

    bool isOnLimit(DateTime day) {
      final total = totalsByDay[day] ?? 0.0;
      return total <= _dailySugarLimit;
    }

    int run = 0;
    DateTime? previousDay;
    for (final day in days) {
      final onLimit = isOnLimit(day);
      final consecutive =
          previousDay != null && day.difference(previousDay).inDays == 1;

      if (onLimit) {
        run = (previousDay != null && consecutive) ? run + 1 : 1;
        if (run > computedLongest) computedLongest = run;
      } else {
        run = 0;
      }
      previousDay = day;
    }

    DateTime cursor = DateTime.now();
    while (true) {
      final dayKey = DateTime(cursor.year, cursor.month, cursor.day);
      if (totalsByDay.containsKey(dayKey) && isOnLimit(dayKey)) {
        computedCurrent += 1;
        cursor = cursor.subtract(const Duration(days: 1));
        if (computedCurrent > 3650) break;
      } else {
        break;
      }
    }

    _currentStreak = computedCurrent;
    _longestStreak = computedLongest < computedCurrent
        ? computedCurrent
        : computedLongest;
  }

  double getTodaySugar() {
    final today = DateTime.now();
    double total = 0.0;
    // sugar entries
    total += _sugarEntries
        .where((entry) {
          final d = DateTime.parse(entry['date']);
          return d.year == today.year && d.month == today.month && d.day == today.day;
        })
        .fold(0.0, (acc, e) => acc + (e['grams'] as num).toDouble());
    // sugar from food entries (if present)
    total += _foodEntries
        .where((entry) {
          final date = DateTime.parse(entry['date']);
          return date.year == today.year && date.month == today.month && date.day == today.day;
        })
        .fold(0.0, (acc, e) => acc + ((e['sugar'] as num?)?.toDouble() ?? 0.0));
    return total;
  }

  Map<String, double> getWeeklySugar() {
    final now = DateTime.now();
    final week = <String, double>{};
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dayName = _getDayName(date.weekday);
      double total = 0.0;
      total += _sugarEntries
          .where((entry) {
            final d = DateTime.parse(entry['date']);
            return d.year == date.year && d.month == date.month && d.day == date.day;
          })
          .fold(0.0, (acc, e) => acc + (e['grams'] as num).toDouble());
      // include sugar recorded within food entries
      total += _foodEntries
          .where((entry) {
            final d = DateTime.parse(entry['date']);
            return d.year == date.year && d.month == date.month && d.day == date.day;
          })
          .fold(0.0, (acc, e) => acc + ((e['sugar'] as num?)?.toDouble() ?? 0.0));
      week[dayName] = total;
    }
    return week;
  }

  /// Weekly totals for protein (grams)
  Map<String, double> getWeeklyProtein() {
    final now = DateTime.now();
    final week = <String, double>{};
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dayName = _getDayName(date.weekday);
      week[dayName] = _foodEntries
          .where((entry) {
            final d = DateTime.parse(entry['date']);
            return d.year == date.year &&
                d.month == date.month &&
                d.day == date.day;
          })
          .fold(0.0, (acc, e) => acc + ((e['protein'] as num?)?.toDouble() ?? 0.0));
    }
    return week;
  }

  /// Weekly totals for fiber (grams)
  Map<String, double> getWeeklyFiber() {
    final now = DateTime.now();
    final week = <String, double>{};
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dayName = _getDayName(date.weekday);
      week[dayName] = _foodEntries
          .where((entry) {
            final d = DateTime.parse(entry['date']);
            return d.year == date.year &&
                d.month == date.month &&
                d.day == date.day;
          })
          .fold(0.0, (acc, e) => acc + ((e['fiber'] as num?)?.toDouble() ?? 0.0));
    }
    return week;
  }

  /// Weekly glycemic index (daily average of GI values for foods with GI)
  Map<String, double> getWeeklyGlycemicIndex() {
    final now = DateTime.now();
    final week = <String, double>{};
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dayName = _getDayName(date.weekday);
      double weightedSum = 0.0;
      double weightTotal = 0.0;
      for (final entry in _foodEntries) {
        final d = DateTime.parse(entry['date']);
        if (d.year == date.year && d.month == date.month && d.day == date.day) {
          final gi = (entry['glycemic_index'] as num?)?.toDouble();
          if (gi != null && gi > 0) {
            final servings = (entry['servings'] as num?)?.toDouble() ?? 1.0;
            final servingGrams = (entry['serving_grams'] as num?)?.toDouble();
            // Prefer explicit serving_grams, otherwise assume 100g for search results,
            // fall back to 30g for generic items.
            final gramsPerServing = servingGrams ?? (servings >= 1.0 && entry.containsKey('serving_grams') ? servingGrams : null) ?? 30.0;
            final totalGrams = gramsPerServing * servings;
            weightedSum += gi * totalGrams;
            weightTotal += totalGrams;
          }
        }
      }
      week[dayName] = weightTotal > 0 ? (weightedSum / weightTotal) : 0.0;
    }
    return week;
  }

  String _getDayName(int weekday) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[weekday - 1];
  }

  void clear() {
    _sugarEntries = [];
    _currentStreak = 0;
    _longestStreak = 0;
    _dailySugarLimit = 25.0;
    notifyListeners();
  }
}
