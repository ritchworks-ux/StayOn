class FamilyMember {
  FamilyMember({
    required this.id,
    required this.name,
    String? role,
    String? avatarColor,
    DateTime? createdAt,
    String? relationship,
    String? avatarEmoji,
    String? colorHex,
    DateTime? updatedAt,
  }) : role = role ?? _roleFromRelationship(relationship),
       avatarColor = avatarColor ?? colorHex ?? '#6DBF7B',
       createdAt = createdAt ?? updatedAt ?? DateTime(1970),
       relationship = relationship ?? role ?? 'viewer',
       avatarEmoji = avatarEmoji ?? '🙂',
       colorHex = colorHex ?? avatarColor ?? '#6DBF7B',
       updatedAt = updatedAt ?? createdAt ?? DateTime(1970);

  final String id;
  final String name;
  final String role;
  final String avatarColor;
  final DateTime createdAt;

  final String relationship;
  final String avatarEmoji;
  final String colorHex;
  final DateTime updatedAt;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'role': role,
      'avatarColor': avatarColor,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory FamilyMember.fromMap(Map<String, Object?> map) {
    final now = DateTime.now();
    return FamilyMember(
      id: map['id'] as String,
      name: map['name'] as String,
      role: map['role'] as String? ?? 'viewer',
      avatarColor: map['avatarColor'] as String? ?? '#6DBF7B',
      createdAt: _optionalDateTime(map['createdAt']) ?? now,
    );
  }

  Map<String, Object?> toJson() {
    return {
      ...toMap(),
      'relationship': relationship,
      'avatarEmoji': avatarEmoji,
      'colorHex': colorHex,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory FamilyMember.fromJson(Map<String, Object?> json) {
    final now = DateTime.now();
    return FamilyMember(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? json['id'] as String
          : now.microsecondsSinceEpoch.toString(),
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? json['name'] as String
          : 'Family Member',
      role: json['role'] as String?,
      avatarColor: json['avatarColor'] as String?,
      createdAt: _optionalDateTime(json['createdAt']) ?? now,
      relationship: json['relationship'] as String?,
      avatarEmoji: json['avatarEmoji'] as String?,
      colorHex: json['colorHex'] as String?,
      updatedAt: _optionalDateTime(json['updatedAt']) ?? now,
    );
  }

  FamilyMember copyWith({
    String? id,
    String? name,
    String? role,
    String? avatarColor,
    DateTime? createdAt,
    String? relationship,
    String? avatarEmoji,
    String? colorHex,
    DateTime? updatedAt,
  }) {
    return FamilyMember(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      avatarColor: avatarColor ?? this.avatarColor,
      createdAt: createdAt ?? this.createdAt,
      relationship: relationship ?? this.relationship,
      avatarEmoji: avatarEmoji ?? this.avatarEmoji,
      colorHex: colorHex ?? this.colorHex,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static String _roleFromRelationship(String? relationship) {
    final normalized = (relationship ?? '').toLowerCase();
    if (normalized == 'me' || normalized == 'owner') {
      return 'owner';
    }
    if (normalized == 'editor') {
      return 'editor';
    }
    return 'viewer';
  }

  static DateTime? _optionalDateTime(Object? value) {
    if (value is DateTime) {
      return value;
    }
    if (value is! String) {
      return null;
    }
    return DateTime.tryParse(value);
  }
}
