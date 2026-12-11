enum VoiceType {
  bajo,
  baritono,
  tenor,
  contralto,
  mezzosoprano,
  soprano,
}

enum EstimateBasis { habla, rangoCantado, combinado }

VoiceType _voiceTypeFromString(String value) {
  return VoiceType.values.firstWhere((type) => type.name == value);
}

EstimateBasis _basisFromString(String value) {
  switch (value) {
    case 'habla':
      return EstimateBasis.habla;
    case 'rango_cantado':
      return EstimateBasis.rangoCantado;
    case 'combinado':
      return EstimateBasis.combinado;
    default:
      throw ArgumentError('basis desconocido: $value');
  }
}

class VoiceTypeEstimate {
  const VoiceTypeEstimate({
    required this.id,
    required this.userId,
    required this.estimatedType,
    required this.basis,
    required this.createdAt,
  });

  factory VoiceTypeEstimate.fromJson(Map<String, dynamic> json) {
    return VoiceTypeEstimate(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      estimatedType: _voiceTypeFromString(json['estimated_type'] as String),
      basis: _basisFromString(json['basis'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  final String id;
  final String userId;
  final VoiceType estimatedType;
  final EstimateBasis basis;
  final DateTime createdAt;
}
