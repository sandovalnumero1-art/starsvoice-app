class VocalRangeResult {
  const VocalRangeResult({
    required this.id,
    required this.userId,
    required this.lowestNoteMidi,
    required this.highestNoteMidi,
    required this.testedAt,
  });

  factory VocalRangeResult.fromJson(Map<String, dynamic> json) {
    return VocalRangeResult(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      lowestNoteMidi: json['lowest_note_midi'] as int,
      highestNoteMidi: json['highest_note_midi'] as int,
      testedAt: DateTime.parse(json['tested_at'] as String),
    );
  }

  final String id;
  final String userId;
  final int lowestNoteMidi;
  final int highestNoteMidi;
  final DateTime testedAt;

  int get rangeSemitones => highestNoteMidi - lowestNoteMidi;
}
