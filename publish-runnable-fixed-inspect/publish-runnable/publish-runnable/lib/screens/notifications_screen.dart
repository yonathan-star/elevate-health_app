import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elevate_health_app/services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _kEnabledKey = 'daily_reminder_enabled';
  static const _kHourKey = 'daily_reminder_hour';
  static const _kMinuteKey = 'daily_reminder_minute';
  static const _kMotivationTipsKey = 'motivation_tips_enabled';

  bool _enabled = false;
  int _hour = 8;
  int _minute = 0;
  bool _loading = true;
  bool _motivationTips = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      _enabled = p.getBool(_kEnabledKey) ?? false;
      _hour = p.getInt(_kHourKey) ?? 8;
      _minute = p.getInt(_kMinuteKey) ?? 0;
      _motivationTips = p.getBool(_kMotivationTipsKey) ?? false;
      _loading = false;
    });
  }

  Future<void> _savePrefs() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kEnabledKey, _enabled);
    await p.setInt(_kHourKey, _hour);
    await p.setInt(_kMinuteKey, _minute);
    await p.setBool(_kMotivationTipsKey, _motivationTips);
  }

  String _formatHHmm() {
    final dt = TimeOfDay(hour: _hour, minute: _minute);
    final h = dt.hourOfPeriod == 0 ? 12 : dt.hourOfPeriod;
    final m = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $ampm';
    // If you prefer 24h: return '${_hour.toString().padLeft(2,'0')}:${_minute.toString().padLeft(2,'0')}';
  }

  Future<void> _applyScheduleIfEnabled() async {
    if (_enabled) {
      await NotificationService.requestNotificationPermissionIfNeeded();

      // Check if notifications are actually enabled
      final notificationsEnabled =
          await NotificationService.areNotificationsEnabled();
      if (!notificationsEnabled) {
        throw Exception(
          'Notifications are not enabled. Please enable them in device settings.',
        );
      }

      await NotificationService.scheduleDailyAt(hour: _hour, minute: _minute);
    }
  }

  Future<void> _toggle(bool v) async {
    setState(() => _enabled = v);
    await _savePrefs();
    if (v) {
      try {
        await _applyScheduleIfEnabled();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Daily reminder set for ${_formatHHmm()}'),
            backgroundColor: const Color(0xFF6ABF69),
          ),
        );
      } catch (e) {
        setState(() => _enabled = false);
        await _savePrefs();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not schedule reminder: $e'),
            backgroundColor: const Color(0xFFF2A93B),
          ),
        );
      }
    } else {
      await NotificationService.cancelDaily();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Daily reminder disabled.'),
          backgroundColor: Color(0xFFF2A93B),
        ),
      );
    }
  }

  Future<void> _toggleMotivationTips(bool v) async {
    setState(() => _motivationTips = v);
    await _savePrefs();
    if (v) {
      // Schedule multiple tips per day (3 by default)
      await NotificationService.scheduleDailyMotivationTips(count: 3);
    } else {
      await NotificationService.cancelDailyMotivationTips();
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked == null) return;
    setState(() {
      _hour = picked.hour;
      _minute = picked.minute;
    });
    await _savePrefs();
    // If enabled, re-schedule at the new time
    await _applyScheduleIfEnabled();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Reminder time set to ${_formatHHmm()}'),
        backgroundColor: const Color(0xFF6ABF69),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Notifications', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onBackground)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Daily Reminder',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2F5132),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Choose a time to get a daily reminder to log your sugar.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 16),
          const SizedBox(height: 8),

          const SizedBox(height: 16),


          SwitchListTile(
            title: const Text('Enable daily reminder'),
            value: _enabled,
            onChanged: _toggle,
            activeThumbColor: const Color(0xFF2F5132),
          ),

          ListTile(
            title: const Text('Reminder time'),
            subtitle: Text(_formatHHmm()),
            trailing: const Icon(Icons.schedule),
            onTap: _pickTime,
          ),

          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('Send me daily motivational tips'),
            value: _motivationTips,
            onChanged: _toggleMotivationTips,
            activeThumbColor: Color(0xFF2F5132),
          ),

          const SizedBox(height: 16),
          FutureBuilder<bool>(
            future: NotificationService.areNotificationsEnabled(),
            builder: (context, snapshot) {
              final enabled = snapshot.data ?? false;
              return Card(
                color: enabled ? Colors.green.shade50 : Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            enabled ? Icons.check_circle : Icons.warning,
                            color: enabled ? Colors.green : Colors.orange,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            enabled
                                ? 'Notifications enabled'
                                : 'Notifications disabled',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: enabled
                                  ? Colors.green.shade700
                                  : Colors.orange.shade700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Tips: On some Android devices you may need to:\n'
                        '• Allow notifications for this app\n'
                        '• Allow exact alarms (Android 12+)\n'
                        '• Disable battery/memory optimizations for this app',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
