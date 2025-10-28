import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/user_profile.dart';
import '../services/notification_service.dart';

class SugarProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _sugarEntries = [];
  List<Map<String, dynamic>> _foodEntries = [];
  List<Map<String, dynamic>> _caloriesBurnedEntries = [];
  int _currentStreak = 0;
  int _longestStreak = 0;
  double _dailySugarLimit = 25.0; // grams
  double _caloriesBurned = 0.0;
  // Streak reminder config: schedule multiple one-off reminders at fixed
  // lead times before next midnight. IDs use a small contiguous range.
  static const int _streakReminderBaseId = 1000;
  static const List<int> _streakReminderLeadMinutes = [600, 360, 120, 60, 30];
  UserProfile? _userProfile;
  // Track whether we've shown an immediate streak reminder today to avoid
  // spamming the user when `_maybeScheduleStreakReminder` is called repeatedly
  // while the app is active.
  DateTime? _lastImmediateStreakNotificationDate;

  List<Map<String, dynamic>> get sugarEntries => _sugarEntries;
  List<Map<String, dynamic>> get foodEntries => _foodEntries;
  List<Map<String, dynamic>> get caloriesBurnedEntries => _caloriesBurnedEntries;
  int get currentStreak => _currentStreak;
  int get longestStreak => _longestStreak;
  double get dailySugarLimit => _dailySugarLimit;
  double get caloriesBurned => _caloriesBurned;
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
    final exists = snap.exists;
    final data = snap.data() ?? {};

    // Only write the minimal missing fields so we don't overwrite existing
    // incoming_friend_requests or friends arrays which may contain pending data.
    final Map<String, dynamic> toWrite = {};
    if (!exists) {
      toWrite['sugar_entries'] = <Map<String, dynamic>>[];
      toWrite['food_entries'] = <Map<String, dynamic>>[];
      toWrite['current_streak'] = 0;
      toWrite['longest_streak'] = 0;
      toWrite['daily_sugar_limit'] = _dailySugarLimit;
      toWrite['calories_burned'] = _caloriesBurned;
      toWrite['created_at'] = FieldValue.serverTimestamp();
    }
    if (data['email'] == null) toWrite['email'] = FirebaseAuth.instance.currentUser?.email;
    if (data['friends'] == null) toWrite['friends'] = <String>[];
    if (data['incoming_friend_requests'] == null) toWrite['incoming_friend_requests'] = <Map<String, dynamic>>[];
    toWrite['updated_at'] = FieldValue.serverTimestamp();

    if (toWrite.isNotEmpty) {
      await ref.set(toWrite, SetOptions(merge: true));
    }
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
    _caloriesBurnedEntries = List<Map<String, dynamic>>.from(data['calories_burned_entries'] ?? []);
    _dailySugarLimit = (data['daily_sugar_limit'] ?? 25.0).toDouble();
  _caloriesBurned = (data['calories_burned'] ?? 0.0).toDouble();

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
      _caloriesBurnedEntries = List<Map<String, dynamic>>.from(freshData['calories_burned_entries'] ?? []);
      _dailySugarLimit = (freshData['daily_sugar_limit'] ?? 25.0).toDouble();
      _caloriesBurned = (freshData['calories_burned'] ?? 0.0).toDouble();
      _recalculateStreaksFromHistory();
      notifyListeners();
      // After loading fresh data, consider scheduling/cancelling a streak reminder
      try {
        await _maybeScheduleStreakReminder();
      } catch (_) {}
    } catch (_) {
      // ignore network errors; cache already shown
    }
  }

  Future<void> addSugarEntry(double grams, String category) async {
    // Always perform a local optimistic update so charts reflect the change
    final entry = {
      'date': DateTime.now().toIso8601String(),
      'grams': grams,
      'category': category,
    };

    _sugarEntries.add(entry);
    _recalculateStreaksFromHistory();
    notifyListeners();

    // Persist to Firestore only when a user is signed in
    if (_uid == null) return;
    // Let errors propagate so callers can decide how to handle them
    await _ensureUserDoc();
    await _saveData();
    // Re-evaluate streak reminder after change
    try {
      await _maybeScheduleStreakReminder();
    } catch (_) {}
  }

  /// Add a full food entry (calories, protein, fiber, sugar) and persist it.
  Future<void> addFoodEntry(Map<String, dynamic> entry) async {
    // Ensure a stable id so UI can reference exact entries for edit/delete
    if (entry['id'] == null) {
      entry['id'] = '${DateTime.now().toIso8601String()}-${math.Random().nextInt(1 << 31)}';
    }
    // entry should contain: id, name, date (iso string), calories, protein, fiber, sugar, meal
    // Ensure carbohydrate field exists: compute from provided per-100g or serving_grams when possible
    try {
      if (entry['carbohydrates'] == null) {
        double carbs = 0.0;
        if (entry.containsKey('carbohydrates_per_100g')) {
          final per100 = (entry['carbohydrates_per_100g'] as num?)?.toDouble() ?? 0.0;
          final servings = (entry['servings'] as num?)?.toDouble() ?? 1.0;
          final servingGrams = (entry['serving_grams'] as num?)?.toDouble() ?? 100.0;
          carbs = per100 * (servingGrams / 100.0) * servings;
        } else if (entry.containsKey('serving_grams') && entry.containsKey('carbohydrates_per_serving')) {
          carbs = (entry['carbohydrates_per_serving'] as num?)?.toDouble() ?? 0.0;
        } else if (entry['sugar'] != null) {
          // At minimum, use sugar grams as a lower-bound for carbohydrates
          carbs = (entry['sugar'] as num?)?.toDouble() ?? 0.0;
        }
        entry['carbohydrates'] = carbs;
      }
    } catch (_) {}
    _foodEntries.add(entry);
    notifyListeners();

    // Persist to Firestore only when a user is signed in
    if (_uid == null) return;
    // Let errors propagate so callers can decide how to handle them
    await _ensureUserDoc();
    await _saveData();
    // Re-evaluate streak reminder after change
    try {
      await _maybeScheduleStreakReminder();
    } catch (_) {}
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

  /// Set the calories burned value for today. This is persisted to the
  /// user's document when signed in. The value is an optimistic update so the
  /// UI reflects the new number immediately.
  Future<void> setCaloriesBurned(double cals) async {
    // set a single numeric total (kept for backward compatibility)
    _caloriesBurned = cals;
    // update or create today's entry (merge semantics)
    final todayKey = DateTime.now();
    final idx = _caloriesBurnedEntries.indexWhere((e) {
      try {
        final d = DateTime.parse(e['date']);
        return d.year == todayKey.year && d.month == todayKey.month && d.day == todayKey.day;
      } catch (_) {
        return false;
      }
    });
    if (idx >= 0) {
      _caloriesBurnedEntries[idx]['calories'] = cals;
    } else {
      final entry = {
        'id': '${DateTime.now().toIso8601String()}-${math.Random().nextInt(1 << 30)}',
        'date': DateTime.now().toIso8601String(),
        'calories': cals,
      };
      _caloriesBurnedEntries.add(entry);
    }
    notifyListeners();
    if (_uid == null) return;
    await _ensureUserDoc();
    await _saveData();
  }

  Future<void> addCaloriesEntry(double calories, {DateTime? when}) async {
    final date = when ?? DateTime.now();
    // merge into existing same-day entry by adding calories
    final idx = _caloriesBurnedEntries.indexWhere((e) {
      try {
        final d = DateTime.parse(e['date']);
        return d.year == date.year && d.month == date.month && d.day == date.day;
      } catch (_) {
        return false;
      }
    });
    if (idx >= 0) {
      final prev = (_caloriesBurnedEntries[idx]['calories'] as num?)?.toDouble() ?? 0.0;
      _caloriesBurnedEntries[idx]['calories'] = prev + calories;
    } else {
      final entry = {
        'id': '${date.toIso8601String()}-${math.Random().nextInt(1 << 30)}',
        'date': date.toIso8601String(),
        'calories': calories,
      };
      _caloriesBurnedEntries.add(entry);
    }
    // Keep the aggregate `_caloriesBurned` in sync with today's total so the
    // UI (which displays `prov.caloriesBurned`) reflects the added amount.
    try {
      final today = DateTime.now();
      final todaysTotal = _caloriesBurnedEntries
          .where((e) {
            try {
              final d = DateTime.parse(e['date']);
              return d.year == today.year && d.month == today.month && d.day == today.day;
            } catch (_) {
              return false;
            }
          })
          .fold(0.0, (acc, e) => acc + ((e['calories'] as num?)?.toDouble() ?? 0.0));
      _caloriesBurned = todaysTotal;
    } catch (_) {}
    notifyListeners();
    if (_uid == null) return;
    await _ensureUserDoc();
    await _saveData();
  }

  Future<bool> deleteCaloriesEntry(Map<String, dynamic> match) async {
    final idx = _caloriesBurnedEntries.indexWhere((e) => e['id'] == match['id']);
    if (idx < 0) return false;
    _caloriesBurnedEntries.removeAt(idx);
    notifyListeners();
    if (_uid == null) return true;
    await _ensureUserDoc();
    await _saveData();
    return true;
  }

  Future<void> updateCaloriesEntry(Map<String, dynamic> match, Map<String, dynamic> updated) async {
    final idx = _caloriesBurnedEntries.indexWhere((e) => e['id'] == match['id']);
    if (idx < 0) return;
    final existing = Map<String, dynamic>.from(_caloriesBurnedEntries[idx]);
    updated.forEach((k, v) => existing[k] = v);
    _caloriesBurnedEntries[idx] = existing;
    notifyListeners();
    if (_uid == null) return;
    await _ensureUserDoc();
    await _saveData();
  }

  /// Return weekly totals (Mon..Sun) for calories burned.
  Map<String, double> getWeeklyCalories() {
    final now = DateTime.now();
    final week = <String, double>{};
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dayName = _getDayName(date.weekday);
      final total = _caloriesBurnedEntries
          .where((entry) {
            try {
              final d = DateTime.parse(entry['date']);
              return d.year == date.year && d.month == date.month && d.day == date.day;
            } catch (_) {
              return false;
            }
          })
          .fold(0.0, (acc, e) => acc + ((e['calories'] as num?)?.toDouble() ?? 0.0));
      week[dayName] = total;
    }
    return week;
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
      'calories_burned_entries': _caloriesBurnedEntries,
      'current_streak': _currentStreak,
      'longest_streak': _longestStreak,
      'daily_sugar_limit': _dailySugarLimit,
      'calories_burned': _caloriesBurned,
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

  /// Reset streak counters to zero. If [clearRecentDays] > 0 then also
  /// remove any sugar/food entries dated within the last [clearRecentDays]
  /// days (inclusive). This helps make the reset persistent because the
  /// streak calculation is derived from history.
  Future<void> resetStreak({int clearRecentDays = 0}) async {
    final today = DateTime.now();
    if (clearRecentDays > 0) {
      final cutoff = DateTime(today.year, today.month, today.day)
          .subtract(Duration(days: clearRecentDays - 1));
      // Remove sugar quick-entries within the window
      _sugarEntries.removeWhere((e) {
        try {
          final d = DateTime.parse(e['date']);
          final day = DateTime(d.year, d.month, d.day);
          return !day.isBefore(cutoff);
        } catch (_) {
          return false;
        }
      });

      // Remove food entries within the window
      _foodEntries.removeWhere((e) {
        try {
          final d = DateTime.parse(e['date']);
          final day = DateTime(d.year, d.month, d.day);
          return !day.isBefore(cutoff);
        } catch (_) {
          return false;
        }
      });
    }

    // Zero counters and persist
    _currentStreak = 0;
    _longestStreak = 0;
    notifyListeners();

    if (_uid == null) {
      // If not signed in, just keep local state cleared
      return;
    }

    await _ensureUserDoc();
    await _saveData();

    // After changing history/streaks, re-evaluate scheduled reminders.
    try {
      await _maybeScheduleStreakReminder();
    } catch (_) {}
  }

  /// Force the recorded history so that the computed `currentStreak` equals
  /// [days]. This is destructive: it removes existing sugar and food entries
  /// and replaces them with a pattern that yields a streak of exactly [days].
  ///
  /// Use only for debugging/admin purposes. [days] will be clamped to 0..365.
  Future<void> forceSetStreak(int days) async {
    final clampDays = days.clamp(0, 365);
    final today = DateTime.now();

    // Clear existing history
    _sugarEntries.clear();
    _foodEntries.clear();

    // Insert zero-gram entries for the last `clampDays` days (so they count
    // as days under the limit). We store a minimal sugar quick-entry for each
    // day so the day is present in the history map.
    for (int i = 0; i < clampDays; i++) {
      final d = today.subtract(Duration(days: i));
      final entry = {
        'date': DateTime(d.year, d.month, d.day).toIso8601String(),
        'grams': 0.0,
        'category': 'forced-zero',
      };
      _sugarEntries.add(entry);
    }

    // Add a breaking day (the day before the streak) with grams > limit so
    // the computed current streak is exactly `clampDays`.
    if (clampDays < 365) {
      final breakDay = today.subtract(Duration(days: clampDays));
      final breakEntry = {
        'date': DateTime(breakDay.year, breakDay.month, breakDay.day).toIso8601String(),
        'grams': _dailySugarLimit + 10.0,
        'category': 'forced-break',
      };
      _sugarEntries.add(breakEntry);
    }

    // Recompute and persist
    _recalculateStreaksFromHistory();
    notifyListeners();

    if (_uid != null) {
      await _ensureUserDoc();
      await _saveData();
      try {
        await _maybeScheduleStreakReminder();
      } catch (_) {}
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
        final removed = _foodEntries.removeAt(idx);
        // Also attempt to remove any matching quick sugar entries that were
        // created when the food was added. This prevents leftover sugar-only
        // entries from keeping the chart/streak inflated when the food is
        // deleted. Match by same day and similar grams and (optionally) name.
        try {
          final rDate = DateTime.parse(removed['date']);
          final rGrams = (removed['sugar'] as num?)?.toDouble();
          final rName = (removed['name'] as String?)?.trim();
          _sugarEntries.removeWhere((e) {
            try {
              final d = DateTime.parse(e['date']);
              final sameDay = d.year == rDate.year && d.month == rDate.month && d.day == rDate.day;
              if (!sameDay) return false;
              final grams = (e['grams'] as num?)?.toDouble();
              if (rGrams != null && grams != null) {
                // allow tiny numeric tolerance
                if ((grams - rGrams).abs() < 0.01) return true;
              }
              // fallback: match by category/name if present
              final cat = (e['category'] as String?)?.trim();
              if (rName != null && cat != null && cat.isNotEmpty && rName.isNotEmpty) {
                if (cat == rName) return true;
              }
            } catch (_) {}
            return false;
          });
        } catch (_) {}
        notifyListeners();
        await _saveData();
        // After deletion, re-evaluate scheduled reminders
        try {
          await _maybeScheduleStreakReminder();
        } catch (_) {}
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
    // Build totals by day using both sugar quick entries and sugar recorded
    // inside food entries. Treat missing days as zero (i.e. not breaking a
    // streak) so days where the user simply didn't log still count as staying
    // under the limit.
    final Map<DateTime, double> totalsByDay = {};

    // Aggregate sugar quick-entries
    for (final entry in _sugarEntries) {
      try {
        final date = DateTime.parse(entry['date']);
        final dayKey = DateTime(date.year, date.month, date.day);
        totalsByDay[dayKey] = (totalsByDay[dayKey] ?? 0.0) + (entry['grams'] as num).toDouble();
      } catch (_) {}
    }

    // Aggregate sugar recorded inside food entries (if present)
    for (final entry in _foodEntries) {
      try {
        final date = DateTime.parse(entry['date']);
        final dayKey = DateTime(date.year, date.month, date.day);
        final sugarFromFood = (entry['sugar'] as num?)?.toDouble() ?? 0.0;
        totalsByDay[dayKey] = (totalsByDay[dayKey] ?? 0.0) + sugarFromFood;
      } catch (_) {}
    }

    // If there are no recorded entries at all, ensure streaks are zero.
    if (_sugarEntries.isEmpty && _foodEntries.isEmpty) {
      _currentStreak = 0;
      _longestStreak = 0;
      return;
    }

    // Ensure we consider the full contiguous date range from the earliest
    // recorded day up to today. Missing days in the map mean zero grams.
    if (totalsByDay.isEmpty) {
      // No consumptions recorded (possibly entries existed but had parsing issues)
      _currentStreak = 0;
      _longestStreak = 0;
      return;
    }

    final sortedDays = totalsByDay.keys.toList()..sort();
    final firstDay = sortedDays.first;
    final today = DateTime.now();
    final endDay = DateTime(today.year, today.month, today.day);

    // Helper to get total for a day (defaults to 0.0)
    double totalFor(DateTime day) => totalsByDay[DateTime(day.year, day.month, day.day)] ?? 0.0;

    int computedLongest = 0;
    int computedCurrent = 0;

    // Compute longest streak by scanning the full date range
    int run = 0;
    DateTime cursor = DateTime(firstDay.year, firstDay.month, firstDay.day);
    while (!cursor.isAfter(endDay)) {
      final onLimit = totalFor(cursor) <= _dailySugarLimit;
      if (onLimit) {
        run += 1;
        if (run > computedLongest) computedLongest = run;
      } else {
        run = 0;
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    // Compute current streak by walking backwards from today and counting
    // consecutive days where total <= limit. Missing days count as 0.
    const int maxBackDays = 365; // don't count an absurdly long streak
    // Walk backwards from today, but cap the scan at `maxBackDays` to avoid
    // an off-by-one safety issue and prevent absurdly large streaks.
    for (int i = 0; i < maxBackDays; i++) {
      final day = endDay.subtract(Duration(days: i));
      final onLimit = totalFor(day) <= _dailySugarLimit;
      if (onLimit) {
        computedCurrent += 1;
      } else {
        break;
      }
    }

    _currentStreak = computedCurrent;
    _longestStreak = computedLongest < computedCurrent ? computedCurrent : computedLongest;
  }

  /// Internal helper: schedule or cancel a one-off streak expiry reminder.
  /// If the user's current streak is > 0 and today's total is still <= limit,
  /// schedule a one-off notification [ _streakReminderMinutesBeforeMidnight ]
  /// minutes before the next midnight that tells the user how much time is
  /// left to log and keep their streak. Otherwise cancel any scheduled reminder.
  Future<void> _maybeScheduleStreakReminder() async {
    try {
      // compute today's total using the same logic as streak calc
      final now = DateTime.now();
      double totalToday = 0.0;
      totalToday += _sugarEntries
          .where((entry) {
            try {
              final d = DateTime.parse(entry['date']);
              return d.year == now.year && d.month == now.month && d.day == now.day;
            } catch (_) {
              return false;
            }
          })
          .fold(0.0, (acc, e) => acc + (e['grams'] as num).toDouble());
      totalToday += _foodEntries
          .where((entry) {
            try {
              final d = DateTime.parse(entry['date']);
              return d.year == now.year && d.month == now.month && d.day == now.day;
            } catch (_) {
              return false;
            }
          })
          .fold(0.0, (acc, e) => acc + ((e['sugar'] as num?)?.toDouble() ?? 0.0));

      // If there's an active streak and today's total is <= limit, schedule
      // multiple reminders at configured lead times; otherwise cancel any
      // previously scheduled reminders in our id range.
      if (_currentStreak > 0 && totalToday <= _dailySugarLimit) {
        // Initialize notification system
        try {
          await NotificationService.init();
        } catch (_) {}

        final tzNow = tz.TZDateTime.now(tz.local);
        final nextMidnight = tz.TZDateTime(tz.local, tzNow.year, tzNow.month, tzNow.day)
            .add(const Duration(days: 1));

        // Cancel any previously scheduled streak reminder ids in our range
        for (int i = 0; i < _streakReminderLeadMinutes.length; i++) {
          try {
            await NotificationService.cancelById(_streakReminderBaseId + i);
          } catch (_) {}
        }

        final title = 'Your streak is at risk 🔥';

        for (int i = 0; i < _streakReminderLeadMinutes.length; i++) {
          final lead = _streakReminderLeadMinutes[i];
          final reminderTime = nextMidnight.subtract(Duration(minutes: lead));

          // Compute a human friendly remaining time
          final Duration until = reminderTime.difference(tzNow);
          final String humanDelta;
          if (until.inHours >= 1) {
            humanDelta = '${until.inHours}h ${until.inMinutes.remainder(60)}m';
          } else if (until.inMinutes >= 1) {
            humanDelta = '${until.inMinutes}m';
          } else {
            humanDelta = 'now';
          }

          final body = _currentStreak > 0
              ? 'You have $_currentStreak day(s). Keep it alive — you have $humanDelta to log before it ends.'
              : 'Keep logging to build your streak.';

          // If reminderTime already passed we previously showed an immediate
          // notification; that caused repeated notifications when this
          // method ran multiple times while the app was active. To avoid
          // spamming, only show a single immediate notification per day (if
          // any lead time already passed) and otherwise schedule future
          // reminders.
          if (reminderTime.isBefore(tzNow.add(const Duration(seconds: 5)))) {
            // Only show one immediate notification per calendar day.
            final shouldShowImmediate = _lastImmediateStreakNotificationDate == null ||
                !(_lastImmediateStreakNotificationDate!.year == tzNow.year &&
                    _lastImmediateStreakNotificationDate!.month == tzNow.month &&
                    _lastImmediateStreakNotificationDate!.day == tzNow.day);
            if (shouldShowImmediate) {
              try {
                await NotificationService.showOnceNow(title, body);
                _lastImmediateStreakNotificationDate = tzNow;
              } catch (_) {}
            }
          } else {
            try {
              await NotificationService.scheduleOnceAt(
                id: _streakReminderBaseId + i,
                when: reminderTime,
                title: title,
                body: body,
              );
            } catch (_) {}
          }
        }
      } else {
        // no active streak or already exceeded limit: cancel all reminders in our range
        for (int i = 0; i < _streakReminderLeadMinutes.length; i++) {
          try {
            await NotificationService.cancelById(_streakReminderBaseId + i);
          } catch (_) {}
        }
      }
    } catch (e) {
      // don't let notification errors crash provider - best-effort cancel any
      // scheduled streak reminders in our id range.
      for (int i = 0; i < _streakReminderLeadMinutes.length; i++) {
        try {
          await NotificationService.cancelById(_streakReminderBaseId + i);
        } catch (_) {}
      }
    }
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

  /// Weekly totals for carbohydrates (includes sugar quick-entries + food entries)
  Map<String, double> getWeeklyCarbs() {
    final now = DateTime.now();
    final week = <String, double>{};
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dayName = _getDayName(date.weekday);
      double total = 0.0;
      // sugar quick entries (these are carbohydrates)
      total += _sugarEntries
          .where((entry) {
            final d = DateTime.parse(entry['date']);
            return d.year == date.year && d.month == date.month && d.day == date.day;
          })
          .fold(0.0, (acc, e) => acc + (e['grams'] as num).toDouble());

      // carbohydrates recorded within food entries
      total += _foodEntries
          .where((entry) {
            final d = DateTime.parse(entry['date']);
            return d.year == date.year && d.month == date.month && d.day == date.day;
          })
          .fold(0.0, (acc, e) => acc + ((e['carbohydrates'] as num?)?.toDouble() ?? 0.0));
      week[dayName] = total;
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
