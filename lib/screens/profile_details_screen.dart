import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/sugar_provider.dart';
import '../widgets/theme_toggle.dart';

class ProfileDetailsScreen extends StatefulWidget {
  const ProfileDetailsScreen({super.key});

  @override
  State<ProfileDetailsScreen> createState() => _ProfileDetailsScreenState();
}

class _ProfileDetailsScreenState extends State<ProfileDetailsScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  String _selectedGender = 'other';
  String _selectedGoal = 'maintenance';
  String _selectedActivity = 'sedentary';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final prov = context.read<SugarProvider>();
      final profile = prov.userProfile;
      if (profile != null) {
        _nameController.text = profile.name;
        _ageController.text = profile.age > 0 ? profile.age.toString() : '';
        if (profile.weightKg != null) _weightController.text = profile.weightKg!.toStringAsFixed(1);
        if (profile.heightCm != null) _heightController.text = profile.heightCm!.toStringAsFixed(0);
        _selectedGender = profile.gender;
        _selectedGoal = profile.healthGoal.isNotEmpty ? profile.healthGoal : _selectedGoal;
        _selectedActivity = profile.activityLevel;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile Details'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: theme.colorScheme.onBackground,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Age'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedGender,
                items: const [
                  DropdownMenuItem(value: 'male', child: Text('Male')),
                  DropdownMenuItem(value: 'female', child: Text('Female')),
                  DropdownMenuItem(value: 'other', child: Text('Other')),
                ],
                onChanged: (v) => setState(() => _selectedGender = v ?? 'other'),
                decoration: const InputDecoration(labelText: 'Gender'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedGoal,
                items: const [
                  DropdownMenuItem(value: 'weight loss', child: Text('Weight Loss')),
                  DropdownMenuItem(value: 'maintenance', child: Text('Maintenance')),
                  DropdownMenuItem(value: 'diabetes management', child: Text('Diabetes Management')),
                ],
                onChanged: (v) => setState(() => _selectedGoal = v ?? 'maintenance'),
                decoration: const InputDecoration(labelText: 'Health Goal'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _weightController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Weight (kg)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _heightController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Height (cm)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedActivity,
                items: const [
                  DropdownMenuItem(value: 'sedentary', child: Text('Sedentary')),
                  DropdownMenuItem(value: 'light', child: Text('Lightly active')),
                  DropdownMenuItem(value: 'moderate', child: Text('Moderately active')),
                  DropdownMenuItem(value: 'active', child: Text('Very active')),
                ],
                onChanged: (v) => setState(() => _selectedActivity = v ?? 'sedentary'),
                decoration: const InputDecoration(labelText: 'Activity level'),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final age = int.tryParse(_ageController.text) ?? 0;
                    final weight = double.tryParse(_weightController.text);
                    final height = double.tryParse(_heightController.text);
                    if (age > 0) {
                      final provider = context.read<SugarProvider>();
                      await provider.updateUserProfile(
                        age: age,
                        gender: _selectedGender,
                        healthGoal: _selectedGoal,
                        name: _nameController.text.trim(),
                        weightKg: weight,
                        heightCm: height,
                        activityLevel: _selectedActivity,
                      );
                      try {
                        await provider.loadData();
                      } catch (_) {}
                      if (!mounted) return;
                      final target = provider.getDailyCalorieTarget();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(target != null
                              ? 'Profile saved. Daily target ${target.toInt()} kcal'
                              : 'Profile saved.'),
                          backgroundColor: const Color(0xFF6ABF69),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please enter a valid age'),
                          backgroundColor: Color(0xFFF2A93B),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  child: const Text('Save Profile'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
