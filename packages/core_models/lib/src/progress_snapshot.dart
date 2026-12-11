class ProgressSnapshot {
  const ProgressSnapshot({
    required this.id,
    required this.userId,
    required this.weekStart,
    required this.practiceMinutes,
    required this.streakDays,
    required this.createdAt,
    this.avgPitchAccuracy,
    this.vocalRangeLowMidi,
    this.vocalRangeHighMidi,
  });

  factory ProgressSnapshot.fromJson(Map<String, dynamic> json) {
    return ProgressSnapshot(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      weekStart: DateTime.parse(json['week_start'] as String),
      avgPitchAccuracy: (json['avg_pitch_accuracy'] as num?)?.toDouble(),
      vocalRangeLowMidi: json['vocal_range_low_midi'] as int?,
      vocalRangeHighMidi: json['vocal_range_high_midi'] as int?,
      practiceMinutes: json['practice_minutes'] as int,
      streakDays: json['streak_days'] as int,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  final String id;
  final String userId;
  final DateTime weekStart;
  final double? avgPitchAccuracy;
  final int? vocalRangeLowMidi;
  final int? vocalRangeHighMidi;
  final int practiceMinutes;
  final int streakDays;
  final DateTime createdAt;
}
