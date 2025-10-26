class UserProfile {
  final String id;
  final String name;
  final String email;
  final String? photoUrl;
  final double? weight;
  final double? height;
  final DateTime? birthDate;
  final String? gender;
  final List<String> dietaryRestrictions;
  final Map<String, dynamic> preferences;

  UserProfile({
    required this.id,
    required this.name,
    required this.email,
    this.photoUrl,
    this.weight,
    this.height,
    this.birthDate,
    this.gender,
    List<String>? dietaryRestrictions,
    Map<String, dynamic>? preferences,
  }) : 
    this.dietaryRestrictions = dietaryRestrictions ?? [],
    this.preferences = preferences ?? {};

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      photoUrl: json['photo_url'] as String?,
      weight: json['weight'] as double?,
      height: json['height'] as double?,
      birthDate: json['birth_date'] != null ? DateTime.parse(json['birth_date']) : null,
      gender: json['gender'] as String?,
      dietaryRestrictions: (json['dietary_restrictions'] as List?)?.cast<String>() ?? [],
      preferences: json['preferences'] as Map<String, dynamic>? ?? {},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'photo_url': photoUrl,
      'weight': weight,
      'height': height,
      'birth_date': birthDate?.toIso8601String(),
      'gender': gender,
      'dietary_restrictions': dietaryRestrictions,
      'preferences': preferences,
    };
  }

  UserProfile copyWith({
    String? id,
    String? name,
    String? email,
    String? photoUrl,
    double? weight,
    double? height,
    DateTime? birthDate,
    String? gender,
    List<String>? dietaryRestrictions,
    Map<String, dynamic>? preferences,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      weight: weight ?? this.weight,
      height: height ?? this.height,
      birthDate: birthDate ?? this.birthDate,
      gender: gender ?? this.gender,
      dietaryRestrictions: dietaryRestrictions ?? this.dietaryRestrictions,
      preferences: preferences ?? this.preferences,
    );
  }
}