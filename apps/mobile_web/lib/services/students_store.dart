import 'dart:convert';
import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:core_models/core_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Una medicion de la voz de un alumno/amigo: tipo de voz y rango en una
/// fecha. Se acumulan para ver si mejoro.
class StudentRecord {
  const StudentRecord({
    required this.date,
    required this.family,
    required this.subtype,
    required this.confidence,
    required this.lowMidi,
    required this.highMidi,
    this.accuracy,
    this.stability,
  });

  final DateTime date;
  final VoiceType family;
  final String subtype;
  final double confidence;
  final int lowMidi;
  final int highMidi;
  final double? accuracy;
  final double? stability;

  int get semitones => highMidi - lowMidi;

  Map<String, dynamic> toJson() => {
    'date': date.toUtc().toIso8601String(),
    'family': family.name,
    'subtype': subtype,
    'confidence': confidence,
    'low': lowMidi,
    'high': highMidi,
    'accuracy': accuracy,
    'stability': stability,
  };

  factory StudentRecord.fromJson(Map<String, dynamic> j) => StudentRecord(
    date: DateTime.parse(j['date'] as String).toLocal(),
    family: VoiceType.values.byName(j['family'] as String),
    subtype: j['subtype'] as String,
    confidence: (j['confidence'] as num).toDouble(),
    lowMidi: j['low'] as int,
    highMidi: j['high'] as int,
    accuracy: (j['accuracy'] as num?)?.toDouble(),
    stability: (j['stability'] as num?)?.toDouble(),
  );
}

/// Alumno o amigo cuya voz guarda un usuario Pro (profesor de canto).
class Student {
  const Student({required this.id, required this.name, this.gender, this.records = const []});

  final String id;
  final String name;

  /// 'female' | 'male' | null: mejora la clasificacion de su voz.
  final String? gender;

  /// De la mas vieja a la mas nueva.
  final List<StudentRecord> records;

  bool? get isMale => switch (gender) {
    'male' => true,
    'female' => false,
    _ => null,
  };

  StudentRecord? get latest => records.isEmpty ? null : records.last;

  Student copyWith({String? name, String? gender, List<StudentRecord>? records}) =>
      Student(id: id, name: name ?? this.name, gender: gender ?? this.gender, records: records ?? this.records);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'gender': gender,
    'records': [for (final r in records) r.toJson()],
  };

  factory Student.fromJson(Map<String, dynamic> j) => Student(
    id: j['id'] as String,
    name: j['name'] as String,
    gender: j['gender'] as String?,
    records: [for (final r in (j['records'] as List? ?? const [])) StudentRecord.fromJson(Map<String, dynamic>.from(r as Map))],
  );
}

/// Carpeta "Mis cantantes" (solo Pro): guardada en el dispositivo y, si hay
/// sesion, espejada en Firestore (users/{uid}/students) para no perderla al
/// cambiar de celular.
class StudentsStore {
  static final _rnd = math.Random();
  static const _key = 'students_v1';

  /// uid de la cuenta: null en demo o sin Firebase (queda solo local).
  static String? userId;

  static CollectionReference<Map<String, dynamic>>? get _cloud {
    final uid = userId;
    if (uid == null) return null;
    try {
      return FirebaseFirestore.instance.collection('users').doc(uid).collection('students');
    } catch (_) {
      return null;
    }
  }

  static Future<List<Student>> load() async {
    var students = await _loadLocal();
    final cloud = _cloud;
    if (cloud != null) {
      try {
        final snap = await cloud.get().timeout(const Duration(seconds: 6));
        if (snap.docs.isNotEmpty || students.isEmpty) {
          final remote = [for (final d in snap.docs) Student.fromJson(d.data())];
          // La nube manda; lo local que no llego a subirse se suma.
          final ids = {for (final s in remote) s.id};
          students = [...remote, ...students.where((s) => !ids.contains(s.id))];
          await _saveLocal(students);
        }
      } catch (_) {}
    }
    students.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return students;
  }

  static Future<Student> add({required String name, String? gender}) async {
    final s = Student(id: '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rnd.nextInt(1 << 30).toRadixString(36)}', name: name.trim(), gender: gender);
    await _put(s);
    return s;
  }

  static Future<Student> addRecord(Student student, VoiceClassification c, {required int low, required int high, double? accuracy, double? stability}) async {
    final r = StudentRecord(
      date: DateTime.now(),
      family: c.family,
      subtype: c.subtype,
      confidence: c.confidence,
      lowMidi: low,
      highMidi: high,
      accuracy: accuracy,
      stability: stability,
    );
    final updated = student.copyWith(records: [...student.records, r]);
    await _put(updated);
    return updated;
  }

  static Future<Student> rename(Student student, String name) async {
    final updated = student.copyWith(name: name.trim());
    await _put(updated);
    return updated;
  }

  static Future<void> remove(Student student) async {
    final all = await _loadLocal();
    all.removeWhere((s) => s.id == student.id);
    await _saveLocal(all);
    try {
      await _cloud?.doc(student.id).delete();
    } catch (_) {}
  }

  static Future<void> _put(Student s) async {
    final all = await _loadLocal();
    final i = all.indexWhere((x) => x.id == s.id);
    if (i < 0) {
      all.add(s);
    } else {
      all[i] = s;
    }
    await _saveLocal(all);
    try {
      await _cloud?.doc(s.id).set(s.toJson());
    } catch (_) {}
  }

  static Future<List<Student>> _loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return [];
      return [for (final j in jsonDecode(raw) as List) Student.fromJson(Map<String, dynamic>.from(j as Map))];
    } catch (_) {
      return [];
    }
  }

  static Future<void> _saveLocal(List<Student> all) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode([for (final s in all) s.toJson()]));
  }
}
