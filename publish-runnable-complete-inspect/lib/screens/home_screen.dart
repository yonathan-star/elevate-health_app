import 'package:elevate_health_app/screens/food_photo_screen.dart';
import 'package:elevate_health_app/screens/health_chat_screen.dart';
import 'package:elevate_health_app/screens/barcode_scanner_screen.dart';
import 'package:elevate_health_app/screens/food_search_screen.dart';
import 'package:elevate_health_app/screens/daily_progress_screen.dart';
import 'package:elevate_health_app/services/barcode_lookup_service.dart';
import 'package:elevate_health_app/services/nutrition_lookup_service.dart';
import 'package:elevate_health_app/widgets/water_widget.dart';
import 'package:elevate_health_app/widgets/weight_widget.dart';
import 'package:elevate_health_app/widgets/streak_widget.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';

import 'package:elevate_health_app/providers/sugar_provider.dart';
// Theme toggle moved to Profile Details
import 'package:elevate_health_app/widgets/app_bottom_nav_bar.dart';
import 'package:elevate_health_app/screens/friends_screen.dart';
import 'package:elevate_health_app/data/videos.dart';
import 'package:elevate_health_app/screens/progress_screen.dart';
import 'package:elevate_health_app/screens/profile_screen.dart';

// ✅ Use package-absolute imports so paths are always correct

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

// Small weekly bar chart for calories burned
class _WeeklyCaloriesChart extends StatelessWidget {
  const _WeeklyCaloriesChart({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SugarProvider>(builder: (ctx, prov, _) {
      final data = prov.getWeeklyCalories();
      final days = data.keys.toList();
      final values = days.map((d) => data[d] ?? 0.0).toList();
      final maxVal = values.isEmpty ? 10.0 : (values.reduce((a, b) => a > b ? a : b));
      final chartMax = maxVal <= 0 ? 10.0 : maxVal * 1.2;
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: chartMax,
            barTouchData: BarTouchData(enabled: true),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (v, m) {
                final idx = v.toInt();
                if (idx < 0 || idx >= days.length) return const SizedBox.shrink();
                return Text(days[idx], style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), fontSize: 11));
              })),
            ),
            borderData: FlBorderData(show: false),
            barGroups: List.generate(values.length, (i) {
              final val = values[i];
              return BarChartGroupData(x: i, barRods: [BarChartRodData(toY: val, color: Theme.of(context).primaryColor, width: 12)]);
            }),
          ),
        ),
      );
    });
  }
}

class _HomeScreenState extends State<HomeScreen> {
  final Map<String, List<Map<String, dynamic>>> _meals = {
    'Breakfast': [],
    'Lunch': [],
    'Dinner': [],
    'Snacks': [],
  };

  Timer? _midnightTimer;
  late final SugarProvider _provider;

  double? _estimateGIFromPer100(double per100) {
    if (per100 <= 0) return null;
    // Simple heuristic: map sugar g/100g to a GI estimate in [20..100]
    final est = 20.0 + (per100 * 0.8); // 0g -> 20, 100g -> 100
    return est > 100.0 ? 100.0 : est;
  }

  int _mealCalories(String meal) => (_meals[meal] ?? []).fold<int>(
    0,
    (sum, item) => sum + (item['cal'] as int? ?? 0),
  );

  int _mealProtein(String meal) => (_meals[meal] ?? []).fold<int>(
    0,
    (sum, item) => sum + (item['protein'] as int? ?? 0),
  );

  int _mealFiber(String meal) => (_meals[meal] ?? []).fold<int>(
    0,
    (sum, item) => sum + (item['fiber'] as int? ?? 0),
  );

  // Reusable meal-guessing heuristics extracted for both barcode and photo flows.
  String? _guessMeal(String nm) {
    final s = nm.toLowerCase();
    final breakfastKeywords = [
      'cereal',
      'oat',
      'porridge',
      'yogurt',
      'milk',
      'egg',
      'bacon',
      'sausage',
      'toast',
      'pancake',
      'waffle',
      'granola',
      'bagel',
      'smoothie',
      'oatmeal',
      'breakfast',
      'banana',
      'fruit',
    ];
    final lunchKeywords = [
      'sandwich',
      'salad',
      'burger',
      'wrap',
      'soup',
      'burrito',
      'taco',
      'pasta',
      'rice',
      'noodle',
      'sushi',
      'pizza',
      'quiche',
      'lunch',
    ];
    final dinnerKeywords = [
      'steak',
      'chicken',
      'roast',
      'dinner',
      'pasta',
      'lasagna',
      'curry',
      'stew',
      'roast',
      'grilled',
      'fish',
      'salmon',
      'beef',
    ];
    final snackKeywords = [
      'cookie',
      'chips',
      'cracker',
      'bar',
      'chocolate',
      'crisps',
      'candy',
      'popcorn',
      'granola',
      'donut',
      'ice cream',
      'snack',
      'pretzel',
      'chips',
      'chip',
    ];

    final matches = <String>{};
    for (final k in breakfastKeywords) {
      if (s.contains(k)) matches.add('Breakfast');
    }
    for (final k in lunchKeywords) {
      if (s.contains(k)) matches.add('Lunch');
    }
    for (final k in dinnerKeywords) {
      if (s.contains(k)) matches.add('Dinner');
    }
    for (final k in snackKeywords) {
      if (s.contains(k)) matches.add('Snacks');
    }

    if (matches.length == 1) return matches.first;
    return null; // ambiguous or unknown
  }

  Future<void> _addFoodDialog(String meal) async {
    final nameC = TextEditingController();
    final calC = TextEditingController();
    final proteinC = TextEditingController();
    final fiberC = TextEditingController();
    // capture provider early so we can persist without using context after awaits
    final provider = Provider.of<SugarProvider>(context, listen: false);

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add to $meal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameC,
              decoration: const InputDecoration(labelText: 'Food name'),
            ),
            TextField(
              controller: calC,
              decoration: const InputDecoration(labelText: 'Calories'),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: proteinC,
              decoration: const InputDecoration(labelText: 'Protein (g)'),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: fiberC,
              decoration: const InputDecoration(labelText: 'Fiber (g)'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameC.text.trim();
              final cal = int.tryParse(calC.text.trim()) ?? 0;
              final protein = int.tryParse(proteinC.text.trim()) ?? 0;
              final fiber = int.tryParse(fiberC.text.trim()) ?? 0;
              if (name.isNotEmpty && cal > 0) {
                Navigator.pop(ctx, {
                  'name': name,
                  'cal': cal,
                  'protein': protein,
                  'fiber': fiber,
                });
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
      if (result != null) {
      // Optimistically update local UI, then persist and refresh from provider
      setState(() => _meals[meal]?.add(result));
      try {
        await provider.addFoodEntry({
          'date': DateTime.now().toIso8601String(),
          'name': result['name'],
          'meal': meal,
          'calories': result['cal'],
          'protein': result['protein'],
          'fiber': result['fiber'],
          'sugar': 0.0,
          'servings': 1.0,
        });
        // Refresh local meals mapping from provider so items gain the persisted id
        _syncMealsFromProvider();
      } catch (_) {}
    }
  }

  int _navIndex = 0;
  String? _manualTip;
  static const List<String> _healthTips = [
    'Drink water instead of sugary drinks today! 💧',
    'Read nutrition labels—sugar hides everywhere! 🕵️‍♂️',
    'Craving sweets? Try fruit for a natural sugar fix. 🍎',
    'Plan your snacks to avoid impulse sugar splurges. 🥒',
    'Celebrate small wins—every sugar-free day counts! 🎉',
    'Get moving! Exercise helps curb sugar cravings. 🏃‍♀️',
    'Sleep well—fatigue can trigger sugar cravings. 😴',
    'Share your goal with a friend for accountability. 🤝',
    'Batch cook healthy meals to avoid sugary takeout. 🍲',
    'Remember: Lower GI foods help steady your energy! 📉',
    'Swap soda for sparkling water with lemon. 🍋',
    'Keep healthy snacks visible, hide the sweets! 👀',
    'Reward yourself with something non-food. 🏅',
    'Practice mindful eating—enjoy every bite. 🧘‍♂️',
    'You’re stronger than your cravings! 💪',
  ];

  String get _todaysTip {
    final now = DateTime.now();
    final idx = now.difference(DateTime(2023, 1, 1)).inDays % _healthTips.length;
    return _healthTips[idx];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SugarProvider>().loadData();
    });
    // Listen for provider changes and sync food entries into local meal lists
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Capture the provider instance once so we don't repeatedly resolve it
      // from an invalid context inside the listener later.
      _provider = context.read<SugarProvider>();
      _provider.addListener(_syncMealsFromProvider);
    });
    // Populate initial meals from provider and schedule daily refresh at midnight
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncMealsFromProvider();
      _scheduleMidnightRefresh();
    });
  }

  @override
  void dispose() {
    try {
      _provider.removeListener(_syncMealsFromProvider);
    } catch (_) {}
    _midnightTimer?.cancel();
    super.dispose();
  }

  // Map provider food entries into the local _meals structure.
  void _syncMealsFromProvider() {
    // If the State has been disposed, abort early. Also use the captured
    // provider instance rather than resolving via `context` which throws
    // when accessed after unmount.
    if (!mounted) return;
    final prov = _provider;
    final entries = prov.foodEntries;
    // Only include entries from today for the home meal tiles. Keep all
    // historical entries in the provider so charts and logs continue to work.
    final today = DateTime.now();
    setState(() {
      _meals.forEach((k, v) => v.clear());
      for (final e in entries) {
        final dateStr = e['date'] as String?;
        if (dateStr == null) continue;
        DateTime entryDate;
        try {
          entryDate = DateTime.parse(dateStr).toLocal();
        } catch (_) {
          continue;
        }
        if (entryDate.year != today.year || entryDate.month != today.month || entryDate.day != today.day) {
          continue; // skip non-today entries for the tiles
        }

        final meal = (e['meal'] as String?) ?? 'Snacks';
        final item = {
          'id': e['id'],
          'name': e['name'] ?? '',
          'cal': e['calories'] ?? e['cal'] ?? 0,
          'protein': e['protein'] ?? 0,
          'fiber': e['fiber'] ?? 0,
          'servings': e['servings'] ?? 1,
        };
        if (_meals.containsKey(meal)) {
          _meals[meal]!.add(item);
        } else {
          _meals['Snacks']!.add(item);
        }
      }
    });
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    var untilMidnight = tomorrow.difference(now);
    // Add a small buffer to ensure date rollover
    untilMidnight += const Duration(seconds: 1);
    _midnightTimer = Timer(untilMidnight, () {
      _syncMealsFromProvider();
      // reschedule for next midnight
      _scheduleMidnightRefresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;
    return Scaffold(
      backgroundColor: colorScheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Elevate Health',
          style: textTheme.titleLarge?.copyWith(
            color: colorScheme.onBackground,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _navIndex == 1
          ? const FriendsScreen()
          : _navIndex == 2
          ? const ProgressScreen()
          : _navIndex == 3
          ? const ProfileScreen()
          : Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 80),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tracker',
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onBackground,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Good morning!',
                              style: textTheme.bodyMedium?.copyWith(color: colorScheme.onBackground.withOpacity(0.7)),
                            ),
                          ],
                        ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    Icons.chat_bubble_outline,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const ElevateScreen(),
                                      ),
                                    );
                                  },
                                ),
                                // Profile quick actions (water, weight) removed — moved to Settings
                              ],
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: <Widget>[
                            // Weekly Streak detector (moved to top above tips)
                            const StreakWidget(),
                            const SizedBox(height: 12),

                            // Daily health tip card (moved down below streak)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: colorScheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.04),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.lightbulb,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Daily Tip',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: colorScheme.onSurface,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          _manualTip ?? _todaysTip,
                                          style: TextStyle(
                                            color: colorScheme.onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    onPressed: () {
                                      // choose a random tip
                                      final rnd =
                                          DateTime.now().millisecondsSinceEpoch;
                                      final idx = rnd % _healthTips.length;
                                      setState(
                                        () => _manualTip = _healthTips[idx],
                                      );
                                    },
                                    child: const Text('New Tip'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Water tracker was here previously; moved to a bottom position
                            // so the water entry control appears at the bottom of the page.
                            const SizedBox(height: 12),
                            const SizedBox(height: 12),
                            // Quick actions: Daily Log, Scan, Search, Progress
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                // Daily Log removed: charts are fed from provider via scanner/search/photo flows
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final localContext = context;
                                    final code = await Navigator.of(localContext).push<String?>(
                                      MaterialPageRoute(
                                        builder: (_) => const BarcodeScannerScreen(),
                                      ),
                                    );
                                    if (!mounted) return;
                                    if (code == null || code.isEmpty) return;

                                    // Delegate to the central handler which looks up product info,
                                    // prompts the user, and persists entries.
                                    await _handleScannedBarcode(code);
                                  },
                                  icon: const Icon(Icons.qr_code_scanner),
                                  label: const Text('Scan'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.colorScheme.primary,
                                    foregroundColor: theme.colorScheme.onPrimary,
                                  ),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () async {
                                      final localContext = context;
                                      final provider = Provider.of<SugarProvider>(localContext, listen: false);
                                      final res = await Navigator.push<Map<String, dynamic>?>(
                                        localContext,
                                        MaterialPageRoute(
                                          builder: (_) => const FoodSearchScreen(),
                                        ),
                                      );
                                      if (!mounted) return;
                                      if (res == null) return;

                                    final name = (res['name'] as String?) ?? 'Food';
                                    final per100Sugar = (res['sugars_per_100g'] as double?) ?? 0.0;
                                    final per100Protein = (res['protein_per_100g'] as double?) ?? 0.0;
                                    final per100Fiber = (res['fiber_per_100g'] as double?) ?? 0.0;
                                    final per100Calories = (res['calories_per_100g'] as double?) ?? 0.0;

                                    final servingsC = TextEditingController(text: '1');
                                    final servings = await showDialog<double?>(
                                      context: localContext,
                                      builder: (ctx) => AlertDialog(
                                        title: Text(name),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text('Sugar per 100g: ${per100Sugar.toStringAsFixed(1)} g'),
                                            Text('Protein per 100g: ${per100Protein.toStringAsFixed(1)} g'),
                                            Text('Fiber per 100g: ${per100Fiber.toStringAsFixed(1)} g'),
                                            Text('Calories per 100g: ${per100Calories.toStringAsFixed(0)} Cal'),
                                            const SizedBox(height: 8),
                                            TextField(
                                              controller: servingsC,
                                              keyboardType: TextInputType.number,
                                              decoration: const InputDecoration(labelText: 'Servings (assume 100g each)'),
                                            ),
                                          ],
                                        ),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                                          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(servingsC.text) ?? 1.0), child: const Text('Add')),
                                        ],
                                      ),
                                    );
                                    if (!mounted) return;
                                    if (servings == null) return;

                                    // Compute totals assuming each 'serving' == 100g (as UI indicates)
                                    final totalSugar = per100Sugar * servings;
                                    final totalCalories = (per100Calories * servings).round();
                                    final totalProtein = (per100Protein * servings).round();
                                    final totalFiber = (per100Fiber * servings).round();
                                    // Approximate carbohydrates: sugar + fiber as a conservative lower-bound
                                    final totalCarbs = (per100Sugar + per100Fiber) * servings;

                                    // Ask which meal and persist via provider and local state
                                    String? chosenMeal = _guessMeal(name);
                                      if (chosenMeal == null) {
                                      final sel = await showDialog<String?>(
                                        context: localContext,
                                        builder: (ctx) => SimpleDialog(
                                          title: const Text('Which meal did you have this for?'),
                                          children: [
                                            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'Breakfast'), child: const Text('Breakfast')),
                                            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'Lunch'), child: const Text('Lunch')),
                                            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'Dinner'), child: const Text('Dinner')),
                                            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'Snacks'), child: const Text('Snacks')),
                                          ],
                                        ),
                                      );
                                      if (!mounted) return;
                                      if (sel == null) return;
                                      chosenMeal = sel;
                                    }

                                    final item = {
                                      'name': name,
                                      'cal': totalCalories,
                                      'protein': totalProtein,
                                      'fiber': totalFiber,
                                      'servings': servings,
                                    };
                                    if (!mounted) return;
                                    setState(() => _meals[chosenMeal!]!.add(item));

                                    try {
                                      // Persist full food entry including sugar so daily logs can show macros
                                      // NOTE: we persist sugar inside the food entry to avoid
                                      // creating a duplicate quick sugar entry which previously
                                      // caused charts to double-count when a user deleted the
                                      // food but not the quick-entry.
                                      await provider.addFoodEntry({
                                        'date': DateTime.now().toIso8601String(),
                                        'name': name,
                                        'meal': chosenMeal,
                                        'calories': totalCalories,
                                        'protein': totalProtein,
                                        'fiber': totalFiber,
                                        'sugar': totalSugar,
                                        'carbohydrates': totalCarbs,
                                        'carbohydrates_per_100g': (per100Sugar + per100Fiber),
                                        'servings': servings,
                                        // For search results we assume each 'serving' == 100g (UI text)
                                        'serving_grams': 100.0,
                                        'glycemic_index': res['glycemic_index'] ?? _estimateGIFromPer100(per100Sugar),
                                      });
                                      // refresh local meals mapping so UI items get persisted ids
                                      _syncMealsFromProvider();
                                    } catch (_) {}
                                  },
                                  icon: const Icon(Icons.search),
                                  label: const Text('Search'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.colorScheme.primary,
                                    foregroundColor:
                                        theme.colorScheme.onPrimary,
                                  ),
                                ),
                                // Reintroduced: 2-Week Challenge entry (Daily Progress)
                                Builder(builder: (ctx) {
                                  // Use the provider's computed streak directly so the
                                  // button matches the StreakWidget and same logic.
                                  final prov = ctx.read<SugarProvider>();
                                  final streak = prov.currentStreak;
                                  final dayIdx = (streak.clamp(0, dailyVideos.length - 1)).toInt();
                                  final dayLabel = dayIdx + 1;
                                  return ElevatedButton.icon(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => DailyProgressScreen(),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.emoji_events_rounded),
                                    label: Text('2 Week Challenge — Day $dayLabel of ${dailyVideos.length}'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: theme.colorScheme.primary,
                                      foregroundColor: theme.colorScheme.onPrimary,
                                    ),
                                  );
                                }),
                              ],
                            ),
                            _buildMealTile(
                              'Breakfast',
                              Icons.breakfast_dining,
                              theme.colorScheme.primary,
                            ),
                            _buildMealTile(
                              'Lunch',
                              Icons.lunch_dining,
                              theme.colorScheme.primary.withAlpha(200),
                            ),
                            _buildMealTile(
                              'Dinner',
                              Icons.dinner_dining,
                              theme.colorScheme.primary.withAlpha(240),
                            ),
                            _buildMealTile(
                              'Snacks',
                              Icons.icecream,
                              theme.colorScheme.primary.withAlpha(180),
                            ),
                            const SizedBox(height: 12),
                            // Water tracker moved under meal tiles as requested
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                children: [
                                  const WaterWidget(),
                                  const SizedBox(height: 12),
                                  // Calories burned card with editable input
                                  Consumer<SugarProvider>(builder: (ctx, prov, _) {
                                    final theme = Theme.of(ctx);
                                    final colorScheme = theme.colorScheme;
                                    final textTheme = theme.textTheme;
                                    final burned = prov.caloriesBurned;
                                    final goal = prov.getDailyCalorieTarget() ?? 200.0;
                                    final pct = (goal > 0) ? (burned / goal).clamp(0.0, 1.0) : 0.0;
                                    return Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: colorScheme.surface,
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0,4)),],
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text('Calories Burned', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.onSurface)),
                                              Text('${burned.round()} Cal', style: textTheme.titleMedium?.copyWith(color: colorScheme.onSurface)),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: theme.brightness == Brightness.dark ? Colors.grey[800] : Colors.grey[200], color: Colors.orange),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Expanded(child: Text('Goal: ${goal.round()} Cal', style: textTheme.bodySmall?.copyWith(color: colorScheme.onSurface))),
                                              IconButton(
                                                tooltip: 'Add calories entry',
                                                onPressed: () async {
                                                  final ctrl = TextEditingController(text: '0');
                                                  final res = await showDialog<int?>(
                                                    context: ctx,
                                                    builder: (dctx) => AlertDialog(
                                                      title: const Text('Add calories burned'),
                                                      content: TextField(
                                                        controller: ctrl,
                                                        keyboardType: TextInputType.number,
                                                        decoration: const InputDecoration(labelText: 'Calories'),
                                                      ),
                                                      actions: [TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(dctx, int.tryParse(ctrl.text.trim())), child: const Text('Add'))],
                                                    ),
                                                  );
                                                  final messenger = ScaffoldMessenger.of(ctx);
                                                  if (res != null) {
                                                    try {
                                                      await prov.addCaloriesEntry(res.toDouble());
                                                      messenger.showSnackBar(const SnackBar(content: Text('Calories added')));
                                                    } catch (e) {
                                                      messenger.showSnackBar(SnackBar(content: Text('Save failed: $e')));
                                                    }
                                                  }
                                                },
                                                icon: const Icon(Icons.add_circle_outline),
                                              ),
                                              TextButton(onPressed: () async {
                                                // open management dialog to edit/delete entries
                                                final items = prov.caloriesBurnedEntries.reversed.toList();
                                                await showDialog<void>(
                                                  context: ctx,
                                                  builder: (dctx) => AlertDialog(
                                                    title: const Text('Manage calories entries'),
                                                    content: SizedBox(
                                                      width: 360,
                                                      child: ListView.builder(
                                                        shrinkWrap: true,
                                                        itemCount: items.length,
                                                        itemBuilder: (c, idx) {
                                                          final e = items[idx];
                                                          final when = DateTime.tryParse(e['date'] ?? '')?.toLocal();
                                                          return ListTile(
                                                            title: Text('${(e['calories'] as num?)?.toInt() ?? 0} Cal'),
                                                            subtitle: Text(when != null ? '${when.year}-${when.month.toString().padLeft(2,'0')}-${when.day.toString().padLeft(2,'0')} ${when.hour.toString().padLeft(2,'0')}:${when.minute.toString().padLeft(2,'0')}' : ''),
                                                            trailing: PopupMenuButton<String>(
                                                              onSelected: (v) async {
                                                                if (v == 'delete') {
                                                                  final ok = await prov.deleteCaloriesEntry(e);
                                                                  if (ok) {
                                                                    Navigator.pop(dctx);
                                                                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Entry deleted')));
                                                                  }
                                                                } else if (v == 'edit') {
                                                                  final ctrl = TextEditingController(text: ((e['calories'] as num?)?.toInt() ?? 0).toString());
                                                                  final edited = await showDialog<int?>(context: dctx, builder: (ed) => AlertDialog(
                                                                    title: const Text('Edit entry'),
                                                                    content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calories')),
                                                                    actions: [TextButton(onPressed: () => Navigator.pop(ed), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ed, int.tryParse(ctrl.text.trim())), child: const Text('Save'))],
                                                                  ));
                                                                  if (edited != null) {
                                                                    try {
                                                                      await prov.updateCaloriesEntry(e, {'calories': edited});
                                                                      Navigator.pop(dctx);
                                                                      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Entry updated')));
                                                                    } catch (err) {
                                                                      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Save failed: $err')));
                                                                    }
                                                                  }
                                                                }
                                                              },
                                                              itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'delete', child: Text('Delete'))],
                                                            ),
                                                          );
                                                        },
                                                      ),
                                                    ),
                                                    actions: [TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('Close'))],
                                                  ),
                                                );
                                              }, child: const Text('Edit')),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          // small weekly bar chart
                                          SizedBox(
                                            height: 90,
                                            child: _WeeklyCaloriesChart(),
                                          ),
                                          const SizedBox(height: 12),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Camera action moved to bottom navigation center. The old
                // floating CameraFab has been removed to keep the UI consistent
                // with the new nav-centered camera button.
              ],
            ),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _navIndex,
        onTap: (i) => setState(() => _navIndex = i),
        centerAction: () async {
          // Tap: open photo flow
            final localContext = context;
            final savedMessenger = ScaffoldMessenger.of(localContext);
            final provider = Provider.of<SugarProvider>(localContext, listen: false);
            final item = await Navigator.push<Map<String, dynamic>?>(
              localContext,
              MaterialPageRoute(
                builder: (_) => const FoodPhotoScreen(),
              ),
            );
            if (!mounted) return;
            if (item == null) return;
            String? chosenMeal = _guessMeal(item['name'] as String? ?? '');
          if (chosenMeal == null) {
            final sel = await showDialog<String?>(
              context: localContext,
              builder: (ctx) => SimpleDialog(
                title: const Text('Which meal did you have this for?'),
                children: [
                  SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'Breakfast'), child: const Text('Breakfast')),
                  SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'Lunch'), child: const Text('Lunch')),
                  SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'Dinner'), child: const Text('Dinner')),
                  SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'Snacks'), child: const Text('Snacks')),
                ],
              ),
            );
            if (!mounted) return;
            if (sel == null) return;
            chosenMeal = sel;
          }
          if (!mounted) return;
          setState(() => _meals[chosenMeal!]!.add(item));
            // Persist photo/model detected item to provider so charts update
          try {
            final sugarVal = (item['sugar'] as num?)?.toDouble() ?? 0.0;
            // Persist sugar inside the food entry (avoid duplicate quick-entry)
            await provider.addFoodEntry({
              'date': DateTime.now().toIso8601String(),
              'name': item['name'],
              'meal': chosenMeal,
              'calories': item['cal'] ?? item['calories'] ?? 0,
              'protein': item['protein'] ?? 0,
              'fiber': item['fiber'] ?? 0,
              'sugar': sugarVal,
              'servings': item['servings'] ?? 1.0,
              'serving_grams': item['serving_grams'],
              'glycemic_index': item['glycemic_index'],
            });
            // ensure the local meals reflect the authoritative provider state
            _syncMealsFromProvider();
          } catch (e) {
            savedMessenger.showSnackBar(SnackBar(content: Text('Save failed: $e')));
          }

          savedMessenger.showSnackBar(
            SnackBar(
              content: Text('Added ${item['cal']} Cal • ${item['protein']} g protein • ${item['fiber']} g fibre to $chosenMeal'),
            ),
          );
        },
        centerLongPress: () async {
          // Long-press: open barcode scanner and handle scanned code
          final code = await Navigator.push<String?>(
            context,
            MaterialPageRoute(
              builder: (_) => const BarcodeScannerScreen(),
            ),
          );
          if (!mounted) return;
          if (code == null || code.isEmpty) return;
          await _handleScannedBarcode(code);
        },
      ),
    );
  }

  Widget _buildMealTile(String meal, IconData icon, Color? iconColor) {
    final foods = _meals[meal] ?? [];
    return ExpansionTile(
      leading: Icon(icon, color: iconColor),
      title: Text(meal),
      subtitle: Text(
        '${_mealCalories(meal)}/${meal == 'Breakfast'
            ? 693
            : meal == 'Lunch'
            ? 832
            : meal == 'Dinner'
            ? 804
            : 444} Cal • ${_mealProtein(meal)} g protein • ${_mealFiber(meal)} g fibre',
      ),
      trailing: IconButton(
        icon: Icon(
          Icons.add_circle,
          color: Theme.of(context).colorScheme.primary,
        ),
        onPressed: () => _addFoodDialog(meal),
      ),
      children: foods.isEmpty
          ? [
              const ListTile(
                title: Text(
                  'No foods added yet.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ]
          : foods.map((f) {
              return ListTile(
                title: Text(f['name'] ?? ''),
                subtitle: Text(
                  '${(f['protein'] as int? ?? 0)} g protein • ${(f['fiber'] as int? ?? 0)} g fibre',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) async {
                    final provider = Provider.of<SugarProvider>(context, listen: false);
                    // try to find the actual saved food entry in provider for today
                    Map<String, dynamic>? matched;
                    if (f.containsKey('id') && f['id'] != null) {
                      final id = f['id'];
                      final idx = provider.foodEntries.indexWhere((e) => e['id'] == id);
                      if (idx >= 0) matched = Map<String, dynamic>.from(provider.foodEntries[idx]);
                    }
                    if (matched == null) {
                      final today = DateTime.now();
                      for (final e in provider.foodEntries) {
                        final d = DateTime.parse(e['date']);
                        if (d.year == today.year && d.month == today.month && d.day == today.day) {
                          if ((e['name'] as String?)?.trim() == (f['name'] as String?)?.trim() &&
                              (e['calories'] as num?)?.toInt() == (f['cal'] as num?)?.toInt() &&
                              (e['meal'] as String?) == meal) {
                            matched = Map<String, dynamic>.from(e);
                            break;
                          }
                        }
                      }
                    }

                    if (v == 'delete') {
                      if (matched != null) {
                        final success = await provider.deleteFoodEntry(matched);
                        if (success) {
                          // Refresh local meals to reflect authoritative provider state
                          _syncMealsFromProvider();
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not delete the entry.')));
                        }
                      } else {
                        // try a looser persisted match (name+meal+today)
                        final today = DateTime.now();
                        final looseIdx = provider.foodEntries.indexWhere((e) {
                          final d = DateTime.parse(e['date']);
                          if (d.year != today.year || d.month != today.month || d.day != today.day) return false;
                          if ((e['name'] as String?)?.trim() != (f['name'] as String?)?.trim()) return false;
                          if ((e['meal'] as String?) != meal) return false;
                          return true;
                        });
                        var deleted = false;
                        if (looseIdx >= 0) {
                          final loose = Map<String, dynamic>.from(provider.foodEntries[looseIdx]);
                          deleted = await provider.deleteFoodEntry(loose);
                        }
                        if (deleted) {
                          _syncMealsFromProvider();
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not delete the entry.')));
                        }
                      }
                    } else if (v == 'edit') {
                      // show edit dialog
                      final nameC = TextEditingController(text: f['name'] ?? '');
                      final servingsC = TextEditingController(text: (f['servings']?.toString() ?? '1'));
                      String selectedMeal = meal;
                      final res = await showDialog<bool?>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Edit entry'),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Name')),
                              TextField(controller: servingsC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Servings')),
                              DropdownButtonFormField<String>(
                                value: selectedMeal,
                                items: ['Breakfast', 'Lunch', 'Dinner', 'Snacks']
                                    .map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                                onChanged: (v) => selectedMeal = v ?? selectedMeal,
                                decoration: const InputDecoration(labelText: 'Meal'),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
                          ],
                        ),
                      );
                        if (res == true) {
                        final updated = {
                          'name': nameC.text.trim(),
                          'servings': double.tryParse(servingsC.text.trim()) ?? (f['servings'] ?? 1),
                          'meal': selectedMeal,
                          'calories': f['cal'],
                          'protein': f['protein'],
                          'fiber': f['fiber'],
                        };
                        if (matched != null) {
                          await provider.updateFoodEntry(matched, updated);
                            // Ensure local UI stays in sync with provider
                            _syncMealsFromProvider();
                        } else {
                          // no persisted match found: create a new persisted entry
                          await provider.addFoodEntry({
                            'date': DateTime.now().toIso8601String(),
                            'name': updated['name'],
                            'meal': updated['meal'],
                            'calories': updated['calories'],
                            'protein': updated['protein'],
                            'fiber': updated['fiber'],
                            'sugar': 0.0,
                            'servings': updated['servings'],
                          });
                            _syncMealsFromProvider();
                        }
                        // update local UI
                        // The authoritative refresh above will update _meals; if the
                        // caller still needs an immediate visual change, trigger a
                        // rebuild (no-op if _syncMealsFromProvider already called).
                        setState(() {});
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                  child: const Icon(Icons.more_vert),
                ),
              );
            }).toList(),
    );
  }

  Future<void> _handleScannedBarcode(String code) async {
    // Lookup product and prompt user to log sugar for the scanned barcode
    final savedContext = context;
    final product = await BarcodeLookupService.fetchProduct(code);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(savedContext);
    final provider = Provider.of<SugarProvider>(savedContext, listen: false);
    if (product == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No product info found for barcode')),
      );
      return;
    }

    final name = (product['name'] as String?) ?? 'Product';
    final servingLabel = (product['serving_size'] as String?) ?? '';

    double? toDouble(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      try {
        return double.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

  double? perServingSugar = toDouble(product['sugars_per_serving']);
  double? perServingProtein = toDouble(product['protein_per_serving']);
  double? perServingFiber = toDouble(product['fiber_per_serving']);
  double? perServingCalories = toDouble(product['calories_per_serving']);

  final per100Sugar = toDouble(product['sugars_per_100g']) ?? 0.0;
  final per100Protein = toDouble(product['protein_per_100g']) ?? 0.0;
  final per100Fiber = toDouble(product['fiber_per_100g']) ?? 0.0;
  final per100Calories = toDouble(product['calories_per_100g']) ?? 0.0;

  double? estimateGIFromPer100(double per100) {
    if (per100 <= 0) return null;
    // Simple heuristic: map sugar g/100g to a GI estimate in [20..100]
    final est = 20.0 + (per100 * 0.8); // 0g -> 20, 100g -> 100
    return est > 100.0 ? 100.0 : est;
  }

    bool sugarEstimatedFlag =
        product['sugars_per_serving_is_estimated'] == true;
    bool proteinEstimatedFlag =
        product['protein_per_serving_is_estimated'] == true;
    bool fiberEstimatedFlag = product['fiber_per_serving_is_estimated'] == true;
    bool caloriesEstimatedFlag =
        product['calories_per_serving_is_estimated'] == true;

    double? parseServingGrams(String label) {
      try {
        final m = RegExp(
          r"(\d+(?:\.\d+)?)\s?g",
          caseSensitive: false,
        ).firstMatch(label);
        if (m != null) return double.parse(m.group(1)!);
      } catch (_) {}
      return null;
    }

    double estimatePerServing(double per100, String label) {
      if (per100 <= 0) return 0.0;
      final grams = parseServingGrams(label);
      final assumed = 30.0; // fallback assumed serving weight when unknown
      final use = grams ?? assumed;
      return per100 * use / 100.0;
    }

    final estSugarPerServing = perServingSugar != null && perServingSugar > 0
        ? perServingSugar
        : estimatePerServing(per100Sugar, servingLabel);
    final estProteinPerServing =
        perServingProtein != null && perServingProtein > 0
        ? perServingProtein
        : estimatePerServing(per100Protein, servingLabel);
    final estFiberPerServing = perServingFiber != null && perServingFiber > 0
        ? perServingFiber
        : estimatePerServing(per100Fiber, servingLabel);
    final estCaloriesPerServing =
        perServingCalories != null && perServingCalories > 0
        ? perServingCalories
        : estimatePerServing(per100Calories, servingLabel);

    // if merge helper derived per-serving from per-100g, mark estimated flags
    final sugarIsEstimated = sugarEstimatedFlag || (perServingSugar == null);
    final proteinIsEstimated =
        proteinEstimatedFlag || (perServingProtein == null);
    final fiberIsEstimated = fiberEstimatedFlag || (perServingFiber == null);
    final caloriesIsEstimated =
        caloriesEstimatedFlag || (perServingCalories == null);

    final servingsC = TextEditingController(text: '1');

    // Show the dialog immediately. The computed estimated values are already
    // available synchronously from product lookup, so we can present the UI
    // without delay and keep interactivity smooth.
    final double? servingsLogged = await showDialog<double?>(
      context: savedContext,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          double parsedServings() => double.tryParse(servingsC.text.trim()) ?? 1.0;

          final s = parsedServings();
          final totalSugar = estSugarPerServing * s;
          final totalProtein = estProteinPerServing * s;
          final totalFiber = estFiberPerServing * s;
          final totalCalories = estCaloriesPerServing * s;

          String fmt(double v, {int digits = 1}) => v > 0 ? v.toStringAsFixed(digits) : 'n/a';

          return AlertDialog(
            title: Text(name),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sugar/serving: ${fmt(estSugarPerServing)} g${sugarIsEstimated ? ' (est.)' : ''}'),
                Text('Protein/serving: ${fmt(estProteinPerServing)} g${proteinIsEstimated ? ' (est.)' : ''}'),
                Text('Fiber/serving: ${fmt(estFiberPerServing)} g${fiberIsEstimated ? ' (est.)' : ''}'),
                Text('Calories/serving: ${estCaloriesPerServing > 0 ? estCaloriesPerServing.toStringAsFixed(0) : 'n/a'}${caloriesIsEstimated ? ' (est.)' : ''}'),
                if (servingLabel.isNotEmpty) Text('Serving size: $servingLabel'),
                const SizedBox(height: 8),
                TextField(controller: servingsC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Servings'), onChanged: (_) => setState(() {})),
                const SizedBox(height: 6),
                Text('Estimated total: ${totalCalories > 0 ? '${totalCalories.toStringAsFixed(0)} Cal • ' : ''}${totalProtein.toStringAsFixed(1)} g protein • ${totalFiber.toStringAsFixed(1)} g fibre • ${totalSugar.toStringAsFixed(1)} g sugar'),
              ],
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, parsedServings()), child: const Text('Add'))],
          );
        },
      ),
    );

    if (servingsLogged == null) {
      return;
    }

  // compute totals
  final totalCalories = (estCaloriesPerServing * servingsLogged).round();
  final totalProtein = (estProteinPerServing * servingsLogged).round();
  final totalFiber = (estFiberPerServing * servingsLogged).round();
  final totalSugar = (estSugarPerServing * servingsLogged);
  // Estimate total carbohydrates: sugar + fiber + estimated starch (conservative)
  final estimatedStarch = ((totalCalories - (totalProtein * 4) - (totalFiber * 2)) / 4).clamp(0.0, double.infinity);
  final totalCarbs = totalSugar + totalFiber + estimatedStarch;

    // Use the class-level _guessMeal helper here.

    String? chosenMeal = _guessMeal(name);

    if (chosenMeal == null) {
      // ask the user which meal
      final sel = await showDialog<String?>(
        context: savedContext,
        builder: (ctx) => SimpleDialog(
          title: const Text('Which meal did you have this for?'),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'Breakfast'),
              child: const Text('Breakfast'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'Lunch'),
              child: const Text('Lunch'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'Dinner'),
              child: const Text('Dinner'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'Snacks'),
              child: const Text('Snacks'),
            ),
          ],
        ),
      );
      if (sel == null) return;
      chosenMeal = sel;
    }

    // Add to meal list
    final item = {
      'name': name,
      'cal': totalCalories,
      'protein': totalProtein,
      'fiber': totalFiber,
      'servings': servingsLogged,
      'protein_is_estimated': proteinIsEstimated,
      'fiber_is_estimated': fiberIsEstimated,
      'calories_is_estimated': caloriesIsEstimated,
    };

    setState(() => _meals[chosenMeal!]!.add(item));

    // Persist to provider so charts / daily log pick it up
  try {
  // add a comprehensive food entry including sugar (do not add a separate
  // quick sugar entry to avoid duplicates when users delete the food)
  final gramsPerServing = parseServingGrams(servingLabel) ?? NutritionLookupService.estimateServingGrams(name, product, 100.0);
      final giValue = product['glycemic_index'] ?? _estimateGIFromPer100(per100Sugar);
      final giEstimated = NutritionLookupService.estimateGlycemicIndexFromPer100(per100Sugar);

      final foodEntry = {
        'date': DateTime.now().toIso8601String(),
        'name': name,
        'meal': chosenMeal,
        'calories': totalCalories,
        'protein': totalProtein,
        'fiber': totalFiber,
        'sugar': totalSugar,
        'carbohydrates': totalCarbs,
        'carbohydrates_per_100g': (per100Sugar + per100Fiber),
        'servings': servingsLogged,
        if (giEstimated != null) 'glycemic_index': giEstimated,
        'serving_grams': gramsPerServing > 0 ? gramsPerServing : null,
      };
      await provider.addFoodEntry(foodEntry);
      // refresh local meal tiles so the added item has the persisted id
      _syncMealsFromProvider();
    } catch (_) {}

    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Added ${item['cal']} Cal • ${item['protein']} g protein • ${item['fiber']} g fibre to $chosenMeal',
        ),
      ),
    );
  }
}
