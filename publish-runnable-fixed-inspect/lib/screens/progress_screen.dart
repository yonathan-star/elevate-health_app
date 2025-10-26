import 'package:flutter/material.dart';
// Removed inline Water/Weight widgets from Progress screen - these live in Settings now
import '../widgets/progress_chart.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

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
          'Progress',
          style: textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: colorScheme.onBackground,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile widgets are now managed in Settings; show a short hint
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0,4)),
                ],
              ),
              child: Text('Manage weight, hydration and activity in Settings → Profile', style: TextStyle(color: colorScheme.onSurface)),
            ),
            const SizedBox(height: 12),
            const ProgressChart(),
            const SizedBox(height: 12),
            // Calories Burned moved to Home screen under the water widget
          ],
        ),
      ),
    );
  }
}
