enum Plan { free, pro }

Plan planFromString(String value) {
  return Plan.values.firstWhere(
    (plan) => plan.name == value,
    orElse: () => Plan.free,
  );
}

class Entitlement {
  const Entitlement({
    required this.userId,
    required this.plan,
    required this.updatedAt,
    this.source,
    this.expiresAt,
  });

  factory Entitlement.fromJson(Map<String, dynamic> json) {
    return Entitlement(
      userId: json['user_id'] as String,
      plan: planFromString(json['plan'] as String),
      source: json['source'] as String?,
      expiresAt: json['expires_at'] == null
          ? null
          : DateTime.parse(json['expires_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  final String userId;
  final Plan plan;
  final String? source;
  final DateTime? expiresAt;
  final DateTime updatedAt;

  bool get isPro => plan == Plan.pro;
}
