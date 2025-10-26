import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../providers/sugar_provider.dart';

class ProgressChart extends StatelessWidget {
  const ProgressChart({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SugarProvider>(
      builder: (context, provider, child) {
        final sugar = provider.getWeeklySugar();
        final protein = provider.getWeeklyProtein();
        final fiber = provider.getWeeklyFiber();
        final gi = provider.getWeeklyGlycemicIndex();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _smallChart(context, 'Sugar (g)', sugar,
                color: const Color(0xFF6ABF69), showLimit: true, limit: provider.dailySugarLimit),
            const SizedBox(height: 12),
            _smallChart(context, 'Protein (g)', protein, color: Colors.blueAccent),
            const SizedBox(height: 12),
            _smallChart(context, 'Fiber (g)', fiber, color: Colors.red),
            const SizedBox(height: 12),
            // Carbohydrates chart (includes sugar quick-entries + food-entry carbs)
            _smallChart(context, 'Carbohydrates (g)', provider.getWeeklyCarbs(), color: Colors.orangeAccent),
            const SizedBox(height: 12),
            _smallChart(context, 'Glycemic Index (avg)', gi, color: Colors.purple),
          ],
        );
      },
    );
  }

  Widget _smallChart(BuildContext context, String title, Map<String, double> data,
      {required Color color, bool showLimit = false, double limit = 0.0}) {
    final days = data.keys.toList();
    final spots = <FlSpot>[];
    for (int i = 0; i < days.length; i++) {
      final val = data[days[i]] ?? 0.0;
      spots.add(FlSpot(i.toDouble(), val));
    }

    final isGI = title.toLowerCase().contains('glycemic') || title.toLowerCase().contains('gi');
    final maxY = (() {
      final maxVal = spots.isEmpty ? 0.0 : spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
      final base = showLimit ? (maxVal > limit ? maxVal : limit) : maxVal;
      final computed = (base <= 0) ? 10.0 : base + base * 0.2;
      // For GI chart, ensure the scale covers 0-100 (typical GI range)
      if (isGI) return computed < 100.0 ? 100.0 : computed;
      return computed;
    })();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0,4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: colorScheme.onSurface)),
              // show a small recent value
              Text(
                spots.isNotEmpty ? spots.last.y.toStringAsFixed(title.contains('GI') ? 0 : 1) : '-',
                style: TextStyle(fontSize: 14, color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 140,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (spots.length - 1).clamp(0, 6).toDouble(),
                minY: 0,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) => FlLine(color: theme.brightness == Brightness.dark ? Colors.grey.withOpacity(0.12) : Colors.grey.withOpacity(0.08), strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 36,
                        getTitlesWidget: (value, meta) {
                          if (isGI) {
                            // show integer ticks for GI
                            return Text(value.toInt().toString(), style: TextStyle(color: colorScheme.onSurface.withOpacity(0.7), fontSize: 11));
                          }
                          return Text(value.toInt().toString(), style: TextStyle(color: colorScheme.onSurface.withOpacity(0.7), fontSize: 11));
                        },
                      ),
                    ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, m) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= days.length) return const SizedBox.shrink();
                        return Text(days[idx], style: TextStyle(color: colorScheme.onSurface.withOpacity(0.8), fontSize: 12));
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (touched) {
                      return touched.map((t) {
                        final y = t.y;
                        return LineTooltipItem(
                          '${days[t.x.toInt()]}\n${y.toStringAsFixed(title.contains('GI') ? 0 : 1)}',
                          TextStyle(color: color, fontWeight: FontWeight.bold),
                        );
                      }).toList();
                    },
                  ),
                ),
                extraLinesData: ExtraLinesData(horizontalLines: showLimit && limit > 0 ? [
                  HorizontalLine(y: limit, color: const Color(0xFFF2A93B), dashArray: const [4,4], strokeWidth: 1.2,
                    label: HorizontalLineLabel(show: true, alignment: Alignment.topLeft, labelResolver: (_) => '${limit.toStringAsFixed(0)} g', style: const TextStyle(color: Color(0xFFF2A93B), fontWeight: FontWeight.bold)),
                  ),
                ] : []),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.2,
                    color: color,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(colors: [color.withOpacity(0.12), color.withOpacity(0.02)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
