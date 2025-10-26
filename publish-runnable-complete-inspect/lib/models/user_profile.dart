class UserProfile {
  final String name;
  final int age;
  final String gender; // 'male', 'female', 'other'
  final String healthGoal; // e.g. 'weight loss', 'maintenance', 'diabetes management'
  final double? weightKg;
  final double? heightCm;
  final String activityLevel; // 'sedentary','light','moderate','active'

  UserProfile({
  required this.name,
  required this.age,
  required this.gender,
  required this.healthGoal,
  this.weightKg,
  this.heightCm,
  this.activityLevel = 'sedentary',
  });

  UserProfile copyWith({
    String? name,
    int? age,
    String? gender,
    String? healthGoal,
    double? weightKg,
    double? heightCm,
    String? activityLevel,
  }) {
    return UserProfile(
      name: name ?? this.name,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      healthGoal: healthGoal ?? this.healthGoal,
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      activityLevel: activityLevel ?? this.activityLevel,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'age': age,
    'gender': gender,
    'healthGoal': healthGoal,
    'weightKg': weightKg,
    'heightCm': heightCm,
    'activityLevel': activityLevel,
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    name: json['name'] ?? '',
    age: json['age'] ?? 0,
    gender: json['gender'] ?? 'other',
    healthGoal: json['healthGoal'] ?? '',
    weightKg: (json['weightKg'] as num?)?.toDouble(),
    heightCm: (json['heightCm'] as num?)?.toDouble(),
    activityLevel: json['activityLevel'] ?? 'sedentary',
  );
}
