class Profile {
  const Profile({
    required this.id,
    required this.authProvider,
    required this.settings,
    required this.createdAt,
    required this.updatedAt,
    this.fullName,
    this.avatarUrl,
  });

  factory Profile.fromJson(Map<String, dynamic> json) {
    return Profile(
      id: json['id'] as String? ?? '',
      fullName: json['full_name'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      authProvider: json['auth_provider'] as String? ?? 'email',
      settings: Map<String, dynamic>.from(json['settings'] as Map? ?? const {}),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ?? DateTime.now(),
    );
  }

  final String id;
  final String? fullName;
  final String? avatarUrl;
  final String authProvider;
  final Map<String, dynamic> settings;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'avatar_url': avatarUrl,
      'auth_provider': authProvider,
      'settings': settings,
    };
  }
}
